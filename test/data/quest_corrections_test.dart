import 'dart:convert';
import 'dart:io';

import 'package:targrid/data/quest_corrections.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:targrid/domain/local_progress.dart';
import 'package:targrid_progress/targrid_progress.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../fixtures/m1/catalog/fixture.dart';

const _key = 'local-quest:synthetic-sort';
const _title = 'Synthetic supply sort';
const _official = 'test-quest-a';

Map<String, Object?> _missing({
  String key = _key,
  String? catalogId,
  String? faction,
  String gameVersion = '0.0.0-fixture',
  String observedOn = '2024-02-29',
  List<Object?>? objectives,
}) => {
  'mode': 'pvp',
  'key': key,
  'gameVersion': gameVersion,
  'observedOn': observedOn,
  'kind': 'missing',
  'title': _title,
  'traderId': 'trader-a',
  'faction': ?faction,
  'catalogId': ?catalogId,
  'objectives': ?objectives,
};

Map<String, Object?> _patch({String id = _official}) => {
  'mode': 'pvp',
  'key': 'local-quest:synthetic-patch',
  'gameVersion': '0.0.0-fixture',
  'observedOn': '2024-02-29',
  'kind': 'patch',
  'catalogId': id,
  'facts': {'minPlayerLevel': 7},
};

Map<String, Object?> _retired({String key = _key, String id = _official}) => {
  'mode': 'pvp',
  'key': key,
  'catalogId': id,
};

List<int> _bundle({
  int version = 1,
  List<Object?> active = const [],
  List<Object?> retired = const [],
}) => utf8.encode(
  jsonEncode({
    'formatVersion': version,
    'corrections': active,
    'retired': retired,
  }),
);

CatalogTask _task({
  String id = _official,
  String name = _title,
  String trader = 'trader-a',
  int? level,
  TaskFaction faction = TaskFaction.unknown,
  List<TaskObjective> objectives = const [],
}) => CatalogTask(
  id: id,
  name: name,
  traderId: trader,
  minPlayerLevel: level,
  faction: faction,
  objectives: objectives,
);

CatalogSnapshot _source(
  Iterable<CatalogTask> tasks, {
  bool translated = true,
}) => CatalogSnapshot(
  mode: GameMode.pvp,
  revision: 'synthetic',
  observedAt: fixtureNow,
  items: {'item-a': saleItem()},
  traders: const {'trader-a': CatalogTrader(id: 'trader-a', name: 'Synthetic')},
  requirements: const [],
  localizationErrors: translated ? const [] : const ['tasks'],
  progressCatalog: ProgressCatalog(tasks: tasks, stations: const []),
);

void main() {
  test('production asset validates without bundling the synthetic example', () {
    final asset = File('assets/quests/corrections.json');
    final example = File('docs/examples/quest-corrections.example.json');
    final production = QuestCorrectionFile.decode(asset.readAsBytesSync());
    final warning = production.capacityWarning;
    if (warning != null) stderr.writeln(warning);
    QuestCorrectionFile.decode(example.readAsBytesSync());
    final exampleKeys = RegExp(r'local-quest:fixture-[a-z0-9-]+')
        .allMatches(example.readAsStringSync())
        .map((match) => match[0]!);
    expect(exampleKeys, isNotEmpty);
    for (final key in exampleKeys) {
      expect(asset.readAsStringSync(), isNot(contains(key)));
    }
    final pubspec =
        loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
    final assets = (pubspec['flutter'] as YamlMap)['assets'] as YamlList;
    expect(assets, contains(asset.path));
    expect(
      assets.whereType<String>().where(
        (entry) =>
            entry == example.path ||
            (entry.endsWith('/') && example.path.startsWith(entry)),
      ),
      isEmpty,
    );
  });

  test('maximum authored identity lengths fit the ledger', () {
    final key = 'local-quest:${'x' * 96}';
    final slug = 'o' * 96;
    final entry = _missing(
      key: key,
      objectives: [
        {'key': slug, 'description': 'Count synthetic fasteners', 'count': 2},
      ],
    );
    final result = QuestCorrectionFile.decode(_bundle(active: [entry]))
        .apply(_source([]));
    final quest = result.catalog!.tasks.single;
    expect(quest.id, key);
    expect(quest.objectives.single.id, '$key/$slug');
    ProgressEventCodec.validateIdentity(quest.id);
    ProgressEventCodec.validateIdentity(quest.objectives.single.id);
    expect(quest.prerequisites, isNull);
  });

  test('oversize quest, objective and retired slugs reject the file', () {
    final long = 'a' * 97;
    for (final payload in [
      _bundle(active: [_missing(key: 'local-quest:$long')]),
      _bundle(
        active: [
          _missing(
            objectives: [
              {'key': long, 'description': 'Synthetic objective'},
            ],
          ),
        ],
      ),
      _bundle(retired: [_retired(key: 'local-quest:$long')]),
    ]) {
      expect(() => QuestCorrectionFile.decode(payload), throwsFormatException);
    }
  });

  test('file bounds are separate and warn before exhausting capacity', () {
    List<Map<String, Object?>> active(int count) => List.generate(
      count,
      (i) => _missing(
        key: 'local-quest:fixture-active-$i',
        catalogId: 'fixture-task-$i',
      ),
    );
    List<Map<String, Object?>> retired(int count) => List.generate(
      count,
      (i) =>
          _retired(key: 'local-quest:fixture-retired-$i', id: 'fixture-old-$i'),
    );
    expect(
      QuestCorrectionFile.decode(_bundle(active: active(204))).capacityWarning,
      isNull,
    );
    expect(
      QuestCorrectionFile.decode(_bundle(active: active(205))).capacityWarning,
      contains('active'),
    );
    expect(
      QuestCorrectionFile.decode(_bundle(retired: retired(300)))
          .capacityWarning,
      isNull,
    );
    for (final payload in [
      _bundle(active: active(257)),
      _bundle(retired: retired(4097)),
      List.filled(1024 * 1024 + 1, 0x20),
    ]) {
      expect(() => QuestCorrectionFile.decode(payload), throwsFormatException);
    }
  });

  test(
    'file rejects duplicate keys, unsupported versions and impossible dates',
    () {
      for (final payload in [
        _bundle(active: [_missing()], retired: [_retired()]),
        _bundle(active: [_missing(observedOn: '2025-02-29')]),
        _bundle(version: 2),
      ]) {
        expect(
          () => QuestCorrectionFile.decode(payload),
          throwsFormatException,
        );
      }
    },
  );

  test('only the official quest remains when the source catches up', () {
    final official = _task(name: '  SYNTHETIC\tSupply   Sort ', level: 2);
    final wrongTrader = _task(id: 'another-trader-quest', trader: 'trader-b');
    final result = QuestCorrectionFile.decode(_bundle(active: [_missing()]))
        .apply(_source([official, wrongTrader]));
    expect(result.catalog!.tasks, [official, wrongTrader]);
    expect(result.aliases.forId(_key)?.officialId, _official);
    expect(
      result.diagnostics.single,
      allOf(contains('caught up'), contains(_official)),
    );
  });

  test(
    'an already corrected source row is reported without a second patch',
    () {
      final source = _source([_task(level: 7)]);
      final result = QuestCorrectionFile.decode(_bundle(active: [_patch()]))
          .apply(source);
      expect(result.catalog, same(source.progressCatalog));
      expect(result.diagnostics.single, contains('caught up'));
    },
  );

  test('ambiguous candidates stay untouched and are reported', () {
    final source = _source([_task(), _task(id: 'test-quest-b')]);
    final result = QuestCorrectionFile.decode(_bundle(active: [_missing()]))
        .apply(source);
    expect(result.catalog, same(source.progressCatalog));
    expect(result.aliases.forId(_key), isNull);
    expect(
      result.diagnostics.single,
      allOf(contains(_key), contains(_official), contains('test-quest-b')),
    );
  });

  test('an observed faction narrows title matches', () {
    final source = _source([
      _task(faction: TaskFaction.bear),
      _task(id: 'test-quest-b', faction: TaskFaction.usec),
    ]);
    final result = QuestCorrectionFile.decode(
      _bundle(active: [_missing(faction: 'usec')]),
    ).apply(source);
    expect(result.aliases.forId(_key)?.officialId, 'test-quest-b');
    expect(result.catalog, same(source.progressCatalog));
  });

  group('upstream Any or unknown faction', () {
    for (final faction in [TaskFaction.any, TaskFaction.unknown]) {
      for (final (observed, opposite) in [
        ('bear', TaskFaction.usec),
        ('usec', TaskFaction.bear),
        ('any', TaskFaction.usec),
      ]) {
        test('${faction.name} remains a candidate for $observed', () {
          final source = _source([
            _task(faction: faction),
            _task(id: 'test-quest-opposite', faction: opposite),
          ]);
          final result = QuestCorrectionFile.decode(
            _bundle(active: [_missing(faction: observed)]),
          ).apply(source);
          expect(result.catalog, same(source.progressCatalog));
          expect(result.aliases.forId(_key)?.officialId, _official);
          expect(result.diagnostics.single, contains('caught up'));
        });
      }

      test('${faction.name} plus an exact match needs a pin', () {
        final source = _source([
          _task(faction: TaskFaction.bear),
          _task(id: 'test-quest-b', faction: faction),
        ]);
        final result = QuestCorrectionFile.decode(
          _bundle(active: [_missing(faction: 'bear')]),
        ).apply(source);
        expect(result.catalog, same(source.progressCatalog));
        expect(result.aliases.forId(_key), isNull);
        expect(
          result.diagnostics.single,
          allOf(contains(_official), contains('test-quest-b'), contains('pin')),
        );
      });
    }
  });

  test('pinning picks one same-title quest', () {
    final source = _source([_task(), _task(id: 'test-quest-b')]);
    final result = QuestCorrectionFile.decode(
      _bundle(active: [_missing(catalogId: 'test-quest-b')]),
    ).apply(source);
    expect(result.catalog, same(source.progressCatalog));
    expect(result.aliases.forId(_key)?.officialId, 'test-quest-b');
    expect(result.aliases.forId(_official), isNull);
  });

  test('retired data resolves the key without recreating the quest', () {
    final source = _source([_task()]);
    final result = QuestCorrectionFile.decode(_bundle(retired: [_retired()]))
        .apply(source);
    expect(result.catalog, same(source.progressCatalog));
    expect(result.aliases.forId(_key)?.officialId, _official);
  });

  test('absent pinned ids do not fall back to title matching', () {
    final source = _source([_task(id: 'not-the-pinned-id')]);
    final result = QuestCorrectionFile.decode(
      _bundle(
        active: [
          _missing(catalogId: _official),
          _patch(id: 'absent-patch'),
        ],
        retired: [_retired(key: 'local-quest:old-key', id: 'absent-retired')],
      ),
    ).apply(source);
    expect(
      result.catalog!.tasksById.keys,
      unorderedEquals(['not-the-pinned-id', _key]),
    );
    expect(result.aliases.forId(_key), isNull);
    expect(result.aliases.forId('local-quest:old-key'), isNull);
    expect(result.diagnostics, hasLength(3));
  });

  test('conflicting identity claims do not pick the first row', () {
    final source = _source([_task()]);
    final result = QuestCorrectionFile.decode(
      _bundle(
        active: [_missing()],
        retired: [_retired(key: 'local-quest:older-key')],
      ),
    ).apply(source);
    expect(result.catalog, same(source.progressCatalog));
    expect(result.aliases.forId(_official), isNull);
    expect(result.diagnostics, hasLength(2));
  });

  test('a missing translation does not create an unverified duplicate', () {
    final source = _source([
      _task(name: 'synthetic-supply-sort'),
    ], translated: false);
    final result = QuestCorrectionFile.decode(_bundle(active: [_missing()]))
        .apply(source);
    expect(result.catalog, same(source.progressCatalog));
    expect(result.aliases.forId(_key), isNull);
    expect(result.diagnostics.single, contains('English'));
  });

  test('objective patch preserves the official id and avoids an upstream duplicate', () {
    final original = _task(
      objectives: [
        TaskObjective(id: 'official-count', description: 'Old name', count: 2),
        TaskObjective(
          id: 'official-other',
          description: 'Already added',
          count: 1,
        ),
      ],
    );
    final patch = _patch()
      ..['objectives'] = [
        {'id': 'official-count', 'description': 'Correct name'},
        {'key': 'other', 'description': 'Already added', 'count': 1},
      ];
    final result = QuestCorrectionFile.decode(_bundle(active: [patch]))
        .apply(_source([original]));
    final objectives = result.catalog!.tasks.single.objectives;
    expect(objectives.map((objective) => objective.id), [
      'official-count',
      'official-other',
    ]);
    expect(objectives.first.description, 'Correct name');
    expect(objectives.first.count, 2);
  });
}
