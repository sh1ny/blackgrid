import 'dart:convert';

import 'package:targrid_progress/targrid_progress.dart';

import '../domain/catalog.dart';
import '../domain/local_progress.dart';
import '../domain/quest_state_aliases.dart';

/// The correction asset listed in the Flutter bundle.
const questCorrectionsAsset = 'assets/quests/corrections.json';

/// The derived task catalog, bindings and diagnostics for one accepted source.
final class QuestCatalogView {
  /// Creates a view without changing the source snapshot.
  const QuestCatalogView(
    this.catalog, {
    this.aliases = const QuestStateAliases.empty(),
    this.diagnostics = const [],
  });

  /// The corrected task catalog, or null when source task data is unavailable.
  final ProgressCatalog? catalog;

  /// The task-state bindings that this view can use.
  final QuestStateAliases aliases;

  /// Plain-language notes identifying corrections that need attention.
  final List<String> diagnostics;
}

const _maxBytes = 1024 * 1024;
const _maxActive = 256;
const _maxRetired = 4096;
const _reportedCandidates = 8;

/// Owner-authored quest observations and retired identities, grouped by mode.
final class QuestCorrectionFile {
  QuestCorrectionFile._(this._entries, this.capacityWarning);

  /// Decodes and validates the whole version-one asset.
  ///
  /// Throws [FormatException] for unsupported, oversized, or malformed data.
  factory QuestCorrectionFile.decode(List<int> bytes) {
    if (bytes.length > _maxBytes) {
      throw const FormatException(
        'Quest corrections exceed the 1 MiB file limit.',
      );
    }
    final root = _object(jsonDecode(utf8.decode(bytes)), 'file');
    _keys(root, const {'formatVersion', 'corrections', 'retired'});
    if (root['formatVersion'] is! int || root['formatVersion'] != 1) {
      throw const FormatException('Unsupported quest correction file version.');
    }
    final active = _list(root['corrections'], 'corrections');
    final retired = _list(root['retired'], 'retired');
    if (active.length > _maxActive || retired.length > _maxRetired) {
      throw const FormatException(
        'Too many active or retired quest correction rows.',
      );
    }
    final entries = <GameMode, List<_Entry>>{};
    final identities = <(GameMode, String)>{};
    void addRows(List<Object?> rows, {required bool retired}) {
      for (final (index, row) in rows.indexed) {
        try {
          final (mode, entry) = _entry(_object(row, 'row'), retired: retired);
          if (!identities.add((mode, entry.key))) {
            throw FormatException(
              'Duplicate key ${entry.key} for ${mode.name}.',
            );
          }
          (entries[mode] ??= []).add(entry);
        } on FormatException catch (error) {
          final list = retired ? 'retired' : 'corrections';
          throw FormatException('$list row ${index + 1}: ${error.message}');
        }
      }
    }

    addRows(active, retired: false);
    addRows(retired, retired: true);
    final nearLimits = [
      if (_nearLimit(active.length, _maxActive)) 'active rows',
      if (_nearLimit(retired.length, _maxRetired)) 'retired rows',
      if (_nearLimit(bytes.length, _maxBytes)) 'file bytes',
    ];
    return QuestCorrectionFile._(
      entries,
      nearLimits.isEmpty
          ? null
          : 'Quest corrections use at least 80% of the limit for ${nearLimits.join(', ')}.',
    );
  }

  final Map<GameMode, List<_Entry>> _entries;

  /// The maintenance warning for an asset nearing any checked limit.
  final String? capacityWarning;

  /// Applies the mode's entries without touching the stored upstream snapshot.
  QuestCatalogView apply(CatalogSnapshot source) {
    final upstream = source.progressCatalog;
    final entries = _entries[source.mode];
    if (entries == null) return QuestCatalogView(upstream);
    if (upstream == null) {
      return const QuestCatalogView(
        null,
        diagnostics: [
          'Quest corrections were not applied because quest data is unavailable.',
        ],
      );
    }

    final titleIndex = <(String, String, TaskFaction?), _TitleMatches>{};
    final titlesAvailable = !source.localizationErrors.contains('tasks');
    if (titlesAvailable) {
      for (final entry in entries) {
        if (entry.title case final title? when entry.catalogId == null) {
          titleIndex.putIfAbsent((
            _titleKey(title),
            entry.traderId!,
            entry.faction,
          ), _TitleMatches.new);
        }
      }
      if (titleIndex.isNotEmpty) {
        for (final task in upstream.tasks) {
          if (task.traderId case final trader?) {
            final title = _titleKey(task.name);
            titleIndex[(title, trader, null)]?.add(task);
            switch (task.faction) {
              case TaskFaction.any || TaskFaction.unknown:
                // Neither unrestricted nor missing data rules out a faction.
                titleIndex[(title, trader, TaskFaction.any)]?.add(task);
                titleIndex[(title, trader, TaskFaction.bear)]?.add(task);
                titleIndex[(title, trader, TaskFaction.usec)]?.add(task);
              case TaskFaction.bear || TaskFaction.usec:
                titleIndex[(title, trader, task.faction)]?.add(task);
            }
          }
        }
      }
    }

    final claims = <(bool, String), int>{};
    final resolutions = <(_Entry, CatalogTask?, String?)>[];
    for (final entry in entries) {
      CatalogTask? target;
      String? issue;
      if (entry.catalogId case final id?) {
        target = upstream.tasksById[id];
        if (target == null) issue = 'official quest $id was not found';
      } else if (!titlesAvailable) {
        issue = 'English quest titles are unavailable';
      } else {
        final matches =
            titleIndex[(
              _titleKey(entry.title!),
              entry.traderId!,
              entry.faction,
            )]!;
        target = matches.single;
        if (matches.count > 1) {
          final ids = matches.ids;
          final more = matches.count - ids.length;
          issue =
              'more than one official quest matches (${ids.join(', ')}'
              '${more > 0 ? ', and $more more' : ''}); pin the correct ID';
        } else if (target != null) {
          try {
            _officialId(target.id, 'official quest ID');
          } on FormatException {
            target = null;
            issue = 'the matching quest has an invalid official ID';
          }
        }
      }
      if (target != null) {
        final claim = (entry.kind != _Kind.patch, target.id);
        claims.update(claim, (count) => count + 1, ifAbsent: () => 1);
      }
      resolutions.add((entry, target, issue));
    }

    final diagnostics = <String>[];
    final aliases = <QuestStateAlias>[];
    final added = <CatalogTask>[];
    final patched = <String, CatalogTask>{};
    for (final (entry, target, issue) in resolutions) {
      final key = entry.key;
      void report(String text) =>
          diagnostics.add('Quest correction $key: $text.');
      if (target != null &&
          claims[(entry.kind != _Kind.patch, target.id)]! > 1) {
        report('more than one entry claims ${target.id}; none applied');
        continue;
      }
      if (entry.kind != _Kind.patch && target != null) {
        aliases.add((
          mode: source.mode,
          provisionalId: key,
          officialId: target.id,
        ));
        if (entry.kind == _Kind.missing) {
          report('tarkov.dev caught up (${target.id})');
        }
        continue;
      }
      if (target == null &&
          (entry.kind != _Kind.missing ||
              (issue != null && entry.catalogId == null))) {
        report(issue!);
        continue;
      }
      try {
        final task = entry.apply(target, source);
        if (target == null) {
          added.add(task);
          if (issue != null) {
            report('$issue; the provisional quest is still in use');
          }
        } else if (identical(task, target)) {
          report('tarkov.dev caught up (${target.id})');
        } else {
          patched[task.id] = task;
        }
      } on FormatException catch (error) {
        report('${error.message}; correction not applied');
      }
    }
    final effective = added.isEmpty && patched.isEmpty
        ? upstream
        : ProgressCatalog(
            tasks: [
              for (final task in upstream.tasks) patched[task.id] ?? task,
              ...added,
            ],
            stations: upstream.stations,
            traders: upstream.traders,
          );
    return QuestCatalogView(
      effective,
      aliases: aliases.isEmpty
          ? const QuestStateAliases.empty()
          : QuestStateAliases(aliases),
      diagnostics: List.unmodifiable(diagnostics),
    );
  }
}

bool _nearLimit(int value, int limit) => value * 5 >= limit * 4;

final _space = RegExp(r'\s+');
String _titleKey(String title) =>
    title.trim().toLowerCase().replaceAll(_space, ' ');

class _TitleMatches {
  int count = 0;
  CatalogTask? single;
  final ids = <String>[];

  void add(CatalogTask task) {
    count++;
    single = count == 1 ? task : null;
    if (ids.length < _reportedCandidates) ids.add(task.id);
  }
}

enum _Kind { missing, patch, retired }

class _Entry {
  const _Entry({
    required this.kind,
    required this.key,
    this.catalogId,
    this.title,
    this.traderId,
    this.faction,
    this.facts = const {},
    this.objectives = const [],
  });

  final _Kind kind;
  final String key;
  final String? catalogId;
  final String? title;
  final String? traderId;
  final TaskFaction? faction;
  final Map<String, Object?> facts;
  final List<_ObjectiveEdit> objectives;

  CatalogTask apply(CatalogTask? upstream, CatalogSnapshot source) {
    final trader = facts['traderId'] as String? ?? traderId;
    if (trader != null && !source.traders.containsKey(trader)) {
      throw FormatException('Trader $trader was not found');
    }
    for (final field in const ['startItemRewards', 'finishItemRewards']) {
      if (facts[field] case final List<Object?> rewards) {
        for (final reward in rewards.cast<Map<String, Object?>>()) {
          if (!source.items.containsKey(reward['itemId'])) {
            throw FormatException(
              'Reward item ${reward['itemId']} was not found',
            );
          }
        }
      }
    }
    final upstreamObjectives = upstream?.objectives ?? const <TaskObjective>[];
    final editedObjectives = _editObjectives(upstreamObjectives);
    final base =
        upstream?.toJson() ??
        {
          'id': key,
          'name': title,
          'traderId': traderId,
          'faction': (faction ?? TaskFaction.unknown).name,
          'objectives': const [],
        };
    if (upstream != null &&
        identical(editedObjectives, upstreamObjectives) &&
        _matches(base, facts)) {
      return upstream;
    }
    return CatalogTask.fromJson({
      ...base,
      ...facts,
      if (!identical(editedObjectives, upstreamObjectives))
        'objectives': editedObjectives
            .map((objective) => objective.toJson())
            .toList(),
    });
  }

  List<TaskObjective> _editObjectives(List<TaskObjective> original) {
    if (objectives.isEmpty) return original;
    final byId = <String, int>{};
    final byDescription = <String, List<int>>{};
    for (final (index, objective) in original.indexed) {
      byId[objective.id] = index;
      if (objective.description case final description?) {
        (byDescription[description] ??= []).add(index);
      }
    }
    final claimed = <int>{};
    List<TaskObjective>? changed;
    for (final edit in objectives) {
      if (edit.id case final id?) {
        final index = byId[id];
        if (index == null) throw FormatException('Objective $id was not found');
        if (!claimed.add(index)) {
          throw FormatException('Objective $id is claimed twice');
        }
        final data = original[index].toJson();
        if (_matches(data, edit.facts)) continue;
        (changed ??= List.of(original))[index] = TaskObjective.fromJson({
          ...data,
          ...edit.facts,
        });
      } else {
        final description = edit.facts['description']! as String;
        int? match;
        for (final index in byDescription[description] ?? const <int>[]) {
          if (!_matches(original[index].toJson(), edit.facts)) continue;
          if (match != null || !claimed.add(index)) {
            throw FormatException(
              'More than one objective match or claim for ${edit.key}',
            );
          }
          match = index;
        }
        if (match != null) continue;
        (changed ??= List.of(original)).add(
          TaskObjective(
            id: '$key/${edit.key}',
            description: description,
            count: edit.facts['count'] as int?,
            optional: edit.facts['optional'] as bool?,
            mapIds: (edit.facts['mapIds'] as List<Object?>?)?.cast<String>(),
          ),
        );
      }
    }
    return changed ?? original;
  }
}

typedef _ObjectiveEdit = ({
  String? id,
  String? key,
  Map<String, Object?> facts,
});

(GameMode, _Entry) _entry(Map<String, Object?> row, {required bool retired}) {
  final mode = switch (row['mode']) {
    'pvp' => GameMode.pvp,
    'pve' => GameMode.pve,
    'seasonal' => GameMode.seasonal,
    _ => throw const FormatException('Expected pvp, pve, or seasonal mode.'),
  };
  final key = _text(row['key'], 'key');
  if (!key.startsWith(questCorrectionKeyPrefix)) {
    throw const FormatException('Quest key must start with local-quest:.');
  }
  _slug(key.substring(questCorrectionKeyPrefix.length));
  final id = row.containsKey('catalogId')
      ? _officialId(row['catalogId'], 'catalogId')
      : null;
  if (retired) {
    _keys(row, const {'mode', 'key', 'catalogId'});
    if (id == null) {
      throw const FormatException('A retired key needs a catalogId.');
    }
    return (mode, _Entry(kind: _Kind.retired, key: key, catalogId: id));
  }

  _text(row['gameVersion'], 'gameVersion');
  final date = _text(row['observedOn'], 'observedOn');
  if (!_dateShape.hasMatch(date) ||
      DateTime.tryParse('${date}T00:00:00Z')
              ?.toIso8601String()
              .substring(0, 10) !=
          date) {
    throw const FormatException('observedOn must be a valid YYYY-MM-DD date.');
  }
  final kind = switch (row['kind']) {
    'missing' => _Kind.missing,
    'patch' => _Kind.patch,
    _ => throw const FormatException('Expected missing or patch kind.'),
  };
  final missing = kind == _Kind.missing;
  _keys(row, {
    'mode',
    'key',
    'catalogId',
    'kind',
    'gameVersion',
    'observedOn',
    'facts',
    'objectives',
    if (missing) ...const {'title', 'traderId', 'faction'},
  });
  if (!missing && id == null) {
    throw const FormatException('A patch needs a catalogId.');
  }
  final facts = row.containsKey('facts')
      ? _object(row['facts'], 'facts')
      : const <String, Object?>{};
  _validateTaskFacts(facts, missing: missing);
  final objectives = row.containsKey('objectives')
      ? _parseObjectives(
          _list(row['objectives'], 'objectives'),
          missing: missing,
        )
      : const <_ObjectiveEdit>[];
  if (!missing && facts.isEmpty && objectives.isEmpty) {
    throw const FormatException('A patch needs observed facts or objectives.');
  }
  return (
    mode,
    _Entry(
      kind: kind,
      key: key,
      catalogId: id,
      title: missing ? _text(row['title'], 'title') : null,
      traderId: missing ? _officialId(row['traderId'], 'traderId') : null,
      faction: row.containsKey('faction') ? _faction(row['faction']) : null,
      facts: facts,
      objectives: objectives,
    ),
  );
}

void _validateTaskFacts(Map<String, Object?> facts, {required bool missing}) {
  for (final MapEntry(key: field, :value) in facts.entries) {
    switch (field) {
      case 'name' when !missing:
        _text(value, field);
      case 'traderId' when !missing:
      case 'mapId':
        _officialId(value, field);
      case 'faction' when !missing:
        _faction(value);
      case 'minPlayerLevel':
        _integer(value, field, minimum: 0);
      case 'restartable' || 'kappaRequired' || 'lightkeeperRequired':
        _bool(value, field);
      case 'startItemRewards' || 'finishItemRewards':
        for (final entry in _list(value, field)) {
          final reward = _object(entry, field);
          _keys(reward, const {'itemId', 'quantity'});
          _officialId(reward['itemId'], 'itemId');
          if (reward.containsKey('quantity')) {
            _integer(reward['quantity'], 'quantity', minimum: 1);
          }
        }
      default:
        throw FormatException('Unsupported task fact: $field.');
    }
  }
}

List<_ObjectiveEdit> _parseObjectives(
  List<Object?> objectives, {
  required bool missing,
}) {
  final result = <_ObjectiveEdit>[];
  final ids = <String>{};
  final keys = <String>{};
  for (final row in objectives) {
    final objective = Map.of(_object(row, 'objective'));
    final id = objective.containsKey('id')
        ? _officialId(objective.remove('id'), 'objective id')
        : null;
    final key = objective.containsKey('key')
        ? _text(objective.remove('key'), 'objective key')
        : null;
    if ((id == null) == (key == null) || (missing && id != null)) {
      throw const FormatException(
        'An objective needs either a known ID or a new key.',
      );
    }
    if (key != null) _slug(key);
    if ((id != null && !ids.add(id)) || (key != null && !keys.add(key))) {
      throw const FormatException('An objective ID or key is repeated.');
    }
    _keys(objective, const {'description', 'count', 'optional', 'mapIds'});
    if (key != null || objective.containsKey('description')) {
      _text(objective['description'], 'description');
    }
    if (objective.containsKey('count')) {
      _integer(objective['count'], 'count', minimum: 1);
    }
    if (objective.containsKey('optional')) {
      _bool(objective['optional'], 'optional');
    }
    if (objective.containsKey('mapIds')) {
      for (final id in _list(objective['mapIds'], 'mapIds')) {
        _officialId(id, 'mapId');
      }
    }
    if (objective.isEmpty) {
      throw const FormatException('An objective edit needs observed fields.');
    }
    result.add((id: id, key: key, facts: objective));
  }
  return result;
}

final _dateShape = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _slugShape = RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,94}[a-z0-9])?$');

void _slug(String value) {
  if (!_slugShape.hasMatch(value)) {
    throw const FormatException(
      'Expected a 1–96 character lowercase ASCII slug.',
    );
  }
}

Map<String, Object?> _object(Object? value, String field) {
  if (value is Map<String, Object?>) return value;
  throw FormatException('Expected an object for $field.');
}

List<Object?> _list(Object? value, String field) {
  if (value is List<Object?>) return value;
  throw FormatException('Expected a list for $field.');
}

void _keys(Map<String, Object?> values, Set<String> allowed) {
  for (final key in values.keys) {
    if (!allowed.contains(key)) throw FormatException('Unknown field: $key.');
  }
}

String _text(Object? value, String field) {
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('Expected non-empty text for $field.');
}

String _officialId(Object? value, String field) {
  final id = _text(value, field);
  if (id != id.trim() || id.startsWith(questCorrectionKeyPrefix)) {
    throw FormatException('Invalid catalog ID for $field.');
  }
  ProgressEventCodec.validateIdentity(id);
  return id;
}

TaskFaction _faction(Object? value) => switch (value) {
  'any' => TaskFaction.any,
  'bear' => TaskFaction.bear,
  'usec' => TaskFaction.usec,
  _ => throw const FormatException('Expected faction any, bear, or usec.'),
};

void _integer(Object? value, String field, {required int minimum}) {
  if (value is! int || value < minimum || value > progressMaxInteger) {
    throw FormatException(
      'Expected a whole number of at least $minimum for $field.',
    );
  }
}

void _bool(Object? value, String field) {
  if (value is! bool) {
    throw FormatException('Expected true or false for $field.');
  }
}

bool _matches(Map<String, Object?> actual, Map<String, Object?> wanted) =>
    wanted.entries.every((entry) => _same(actual[entry.key], entry.value));

bool _same(Object? a, Object? b) {
  if (a == b) return true;
  if (a is List<Object?> && b is List<Object?> && a.length == b.length) {
    for (var index = 0; index < a.length; index++) {
      if (!_same(a[index], b[index])) return false;
    }
    return true;
  }
  if (a is Map<String, Object?> && b is Map<String, Object?>) {
    return _matches(a, b);
  }
  return false;
}
