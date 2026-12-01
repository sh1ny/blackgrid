import 'dart:async';

import 'package:targrid/application/local_progress_access.dart';
import 'package:targrid/application/manual_progress_controller.dart';
import 'package:targrid/application/raid_lifecycle_controller.dart';
import 'package:targrid/application/raid_timers_controller.dart';
import 'package:targrid/application/task_log_progress_controller.dart';
import 'package:targrid/data/database.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:targrid/domain/local_progress.dart';
import 'package:targrid/domain/local_progress_store.dart';
import 'package:targrid/domain/progress_wipe_store.dart';
import 'package:targrid/domain/quest_state_aliases.dart';
import 'package:targrid/domain/raid_lifecycle.dart';
import 'package:targrid_progress/targrid_progress.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const _pve = GameMode.pve;
const _pvp = GameMode.pvp;
const _level = ProgressTarget(
  kind: ProgressEntityKind.player,
  id: 'self',
  field: ProgressField.level,
);
const _faction = ProgressTarget(
  kind: ProgressEntityKind.player,
  id: 'self',
  field: ProgressField.faction,
);
const _edition = ProgressTarget(
  kind: ProgressEntityKind.player,
  id: 'self',
  field: ProgressField.edition,
);
ProgressTarget _trader(String id) => ProgressTarget(
  kind: ProgressEntityKind.trader,
  id: id,
  field: ProgressField.loyalty,
);
ProgressTarget _station(String id) => ProgressTarget(
  kind: ProgressEntityKind.station,
  id: id,
  field: ProgressField.level,
);
ProgressTarget _task(String id) => ProgressTarget(
  kind: ProgressEntityKind.task,
  id: id,
  field: ProgressField.state,
);

ProgressTarget _objectiveCount(String id) => ProgressTarget(
  kind: ProgressEntityKind.objective,
  id: id,
  field: ProgressField.count,
);
ProgressTarget _objectiveComplete(String id) => ProgressTarget(
  kind: ProgressEntityKind.objective,
  id: id,
  field: ProgressField.complete,
);

ProgressCatalog _catalog({int extraTasks = 0}) => ProgressCatalog(
  tasks: [
    CatalogTask(id: 'debut', name: 'Debut'),
    CatalogTask(
      id: 'quest',
      name: 'Quest',
      objectives: [
        TaskObjective(id: 'single'),
        TaskObjective(id: 'counter', count: 5),
        TaskObjective(id: 'one', count: 1),
        TaskObjective(id: 'fraction', count: 2.5),
      ],
    ),
    for (var i = 0; i < extraTasks; i++)
      CatalogTask(id: 'task-$i', name: 'Shared task $i'),
  ],
  stations: [
    for (final id in ['medstation', 'library', 'booze'])
      HideoutStation(
        id: id,
        name: id,
        levels: [
          for (var level = 1; level <= 3; level++)
            StationLevel(id: '$id-$level', level: level),
        ],
      ),
  ],
  traders: [
    CatalogTraderLevels(
      id: 'fence',
      name: 'Fence',
      normalizedName: 'fence',
      levels: [1, 2, 3],
    ),
    CatalogTraderLevels(
      id: 'lightkeeper',
      name: 'Lightkeeper',
      normalizedName: 'lightkeeper',
      levels: [1],
    ),
    CatalogTraderLevels(
      id: 'unknown',
      name: 'Unknown',
      normalizedName: 'unknown',
      levels: null,
    ),
  ],
);

CatalogSnapshot _snapshot(GameMode mode, ProgressCatalog? catalog) =>
    CatalogSnapshot(
      mode: mode,
      revision: 'fixture',
      observedAt: DateTime.utc(2026, 1, 1),
      items: const {},
      traders: const {},
      requirements: const [],
      progressCatalog: catalog,
    );

class _Catalog extends ChangeNotifier implements RaidTimerCatalogSource {
  @override
  GameMode mode = _pve;
  @override
  CatalogSnapshot? snapshot = _snapshot(_pve, _catalog());

  void changed() => notifyListeners();
}

class _Mode extends ChangeNotifier {
  GameMode value = _pve;
  void change(GameMode mode) {
    value = mode;
    notifyListeners();
  }

  void unchanged() => notifyListeners();
}

class _Access extends ChangeNotifier implements LocalProgressAccess {
  @override
  bool loaded = true;
  @override
  String? loadError;
  @override
  int progressRevision = 0;
  @override
  final Map<GameMode, ProgressWipe> wipes = {
    for (final mode in [_pve, _pvp])
      mode: ProgressWipe(
        mode: mode,
        cycleId: '${mode.name}-cycle',
        startDate: DateTime(2026, 1, 1),
        lastFolder: null,
        updatedAtMs: 0,
      ),
  };
  @override
  final Set<GameMode> unavailableModes = {};

  final Map<GameMode, Map<ProgressTarget, ProgressEvent>> heads = {
    _pve: {},
    _pvp: {},
  };
  final List<(GameMode, ProgressTarget, ProgressValue)> writes = [];
  final List<(String, GameMode, String, String)> controls = [];
  final List<GameMode> reads = [];
  final Map<String, ProgressEvent> events = {};
  final Map<String, ProgressEvent?> predecessors = {};
  Completer<void>? holdWrite;
  Completer<void>? holdRead;
  ProgressStoreFailure? nextWriteFailure;
  ProgressStoreFailure? nextReadFailure;
  int _nextId = 0;

  ProgressEvent seed(
    GameMode mode,
    ProgressTarget target,
    ProgressValue value, {
    ProgressSource source = ProgressSource.manual,
    String? undoOf,
  }) {
    final event = ProgressEvent(
      eventId: 'event-${++_nextId}',
      deviceId: 'device',
      occurredAtMs: _nextId,
      scope: wipes[mode]!.scope,
      source: source,
      target: target,
      value: value,
      undoOf: undoOf,
    );
    predecessors[event.eventId] = heads[mode]![target];
    events[event.eventId] = event;
    heads[mode]![target] = event;
    return event;
  }

  void signal({bool revision = false}) {
    if (revision) progressRevision++;
    notifyListeners();
  }

  @override
  Future<ProgressResult<LocalProgressSnapshot>> readCurrent(
    GameMode mode,
  ) async {
    reads.add(mode);
    final failure = nextReadFailure;
    nextReadFailure = null;
    final wipe = wipes[mode];
    final snapshot = LocalProgressSnapshot(
      scope: wipe?.scope,
      winners: Map.of(heads[mode] ?? {}),
    );
    final gate = holdRead;
    if (gate != null) await gate.future;
    if (failure != null) return ProgressFailure(failure);
    return ProgressSuccess(snapshot);
  }

  @override
  Future<ProgressResult<ProgressEvent>> appendManual(
    GameMode mode,
    ProgressTarget target,
    ProgressValue value, {
    ProgressWriteFence? fence,
  }) async {
    writes.add((mode, target, value));
    final gate = holdWrite;
    if (gate != null) await gate.future;
    final failure = nextWriteFailure;
    nextWriteFailure = null;
    if (failure != null) return ProgressFailure(failure);
    wipes.putIfAbsent(
      mode,
      () => ProgressWipe(
        mode: mode,
        cycleId: '${mode.name}-new',
        startDate: DateTime(2026, 1, 1),
        lastFolder: null,
        updatedAtMs: 0,
      ),
    );
    return ProgressSuccess(seed(mode, target, value));
  }

  @override
  Future<ProgressResult<ProgressEvent>> undo(
    GameMode mode,
    String cycleId,
    String targetEventId, {
    ProgressWriteFence? fence,
    QuestUndoAnchor? questUndo,
  }) async {
    controls.add(('undo', mode, cycleId, targetEventId));
    final target = events[targetEventId]!;
    final previous = predecessors[targetEventId];
    return ProgressSuccess(
      seed(
        mode,
        target.target,
        previous?.value ?? const ProgressUnset(),
        undoOf: targetEventId,
      ),
    );
  }

  @override
  Future<ProgressResult<ProgressEvent>> redo(
    GameMode mode,
    String cycleId,
    String undoEventId, {
    ProgressWriteFence? fence,
    QuestUndoAnchor? questUndo,
  }) async {
    controls.add(('redo', mode, cycleId, undoEventId));
    final compensation = events[undoEventId]!;
    final original = events[compensation.undoOf]!;
    return ProgressSuccess(seed(mode, original.target, original.value));
  }
}

Future<void> _until(Listenable source, bool Function() condition) async {
  if (condition()) return;
  final done = Completer<void>();
  void listener() {
    if (condition() && !done.isCompleted) done.complete();
  }

  source.addListener(listener);
  try {
    if (condition() && !done.isCompleted) done.complete();
    await done.future;
  } finally {
    source.removeListener(listener);
  }
}

class _Harness {
  final access = _Access();
  final catalog = _Catalog();
  final mode = _Mode();
  late final ManualProgressController controller = ManualProgressController(
    access: access,
    catalog: catalog,
    modeChanges: mode,
    effectiveMode: () => mode.value,
  );

  Future<void> attach() async {
    controller.attach();
    await _until(
      controller,
      () => controller.scope == access.wipes[mode.value]?.scope,
    );
  }

  Future<void> shown(ProgressTarget target, ProgressValue value) =>
      _until(controller, () => controller.value(target) == value);

  void dispose() {
    controller.dispose();
    access.dispose();
    catalog.dispose();
    mode.dispose();
  }
}

void main() {
  _writeFenceTests();

  late _Harness h;
  setUp(() => h = _Harness());
  tearDown(() => h.dispose());

  test('edition choices come from the edition table', () async {
    await h.attach();
    expect(h.controller.editions.toSet(), editionTable.editions);
    for (final edition in editionTable.editions) {
      await h.controller.setEdition(edition);
      expect(h.access.writes.last, (_pve, _edition, ProgressText(edition)));
    }
    final count = h.access.writes.length;
    await h.controller.setEdition('not-an-edition');
    expect(h.access.writes, hasLength(count));
    for (final faction in ['bear', 'usec']) {
      await h.controller.setFaction(faction);
      expect(h.access.writes.last, (_pve, _faction, ProgressText(faction)));
    }
    final afterFactions = h.access.writes.length;
    await h.controller.setFaction('invalid');
    expect(h.access.writes, hasLength(afterFactions));
  });

  test('level outside 1-79 is rejected before the queue', () async {
    await h.attach();
    for (final input in ['0', '80', '-1', 'abc', '1.5', '', '1e1']) {
      await h.controller.setLevel(input);
      expect(h.access.writes, isEmpty, reason: input);
      expect(h.controller.failure(_level), isNotNull, reason: input);
    }
    for (final input in ['1', '79']) {
      await h.controller.setLevel(input);
      expect(h.access.writes.last, (
        _pve,
        _level,
        ProgressInteger(int.parse(input)),
      ));
    }
  });

  test('loyalty choices follow the trader\'s catalog levels', () async {
    await h.attach();
    final fence = h.controller.traders.singleWhere((t) => t.id == 'fence');
    expect(fence.levels, [1, 2, 3]);
    for (final level in [1, 2, 3]) {
      await h.controller.setLoyalty('fence', level);
      expect(h.access.writes.last, (
        _pve,
        _trader('fence'),
        ProgressInteger(level),
      ));
    }
    final count = h.access.writes.length;
    for (final level in [0, 4]) {
      await h.controller.setLoyalty('fence', level);
    }
    await h.controller.setLoyalty('unknown', 1);
    expect(h.access.writes, hasLength(count));
  });

  test('single-level traders are not listed', () async {
    await h.attach();
    expect(h.controller.traders.map((t) => t.id), ['fence']);
    await h.controller.setLoyalty('lightkeeper', 1);
    expect(h.access.writes, isEmpty);
  });

  test('without a task catalog only player values are editable', () async {
    h.catalog.snapshot = _snapshot(_pve, null);
    await h.attach();
    expect(h.controller.progressCatalog, isNull);
    expect(h.controller.traders, isEmpty);
    expect(h.controller.stations, isEmpty);
    expect(h.controller.searchTasks('debut'), isEmpty);
    await h.controller.setLoyalty('fence', 1);
    await h.controller.setStationLevel('medstation', 1);
    await h.controller.setTaskState('debut', ProgressTaskStatus.finished);
    expect(h.access.writes, isEmpty);
    await h.controller.setLevel('34');
    await h.controller.setFaction('usec');
    await h.controller.setEdition('standard');
    expect(h.access.writes.map((w) => w.$2), [_level, _faction, _edition]);
    h.catalog.snapshot = _snapshot(_pvp, _catalog());
    h.catalog.mode = _pvp;
    h.catalog.changed();
    expect(h.controller.progressCatalog, isNull);
    expect(h.controller.traders, isEmpty);
    expect(h.controller.stations, isEmpty);
    expect(h.controller.searchTasks('debut'), isEmpty);
    final count = h.access.writes.length;
    await h.controller.setStationLevel('medstation', 2);
    expect(h.access.writes, hasLength(count));
  });

  test(
    'an older catalog without trader levels retains tasks and stations',
    () async {
      final full = _catalog();
      h.catalog.snapshot = _snapshot(
        _pve,
        ProgressCatalog(tasks: full.tasks, stations: full.stations),
      );
      await h.attach();
      expect(h.controller.traders, isEmpty);
      expect(
        h.controller.stations.map((station) => station.id),
        contains('medstation'),
      );
      expect(h.controller.searchTasks('debut').map((task) => task.id), [
        'debut',
      ]);
      await h.controller.setLoyalty('fence', 1);
      expect(h.access.writes, isEmpty);
      await h.controller.setStationLevel('medstation', 1);
      expect(h.access.writes.single.$2, _station('medstation'));
    },
  );

  test(
    'a catalog snapshot from another mode cannot validate entries',
    () async {
      h.catalog.snapshot = _snapshot(_pvp, _catalog());
      await h.attach();
      expect(h.controller.progressCatalog, isNull);
      expect(h.controller.searchTasks('debut'), isEmpty);
      await h.controller.setLoyalty('fence', 1);
      await h.controller.setStationLevel('medstation', 1);
      await h.controller.setTaskState('debut', ProgressTaskStatus.finished);
      expect(h.access.writes, isEmpty);
    },
  );

  test('station level is bounded by catalog levels', () async {
    await h.attach();
    await h.controller.setStationLevel('medstation', 2);
    expect(h.access.writes.single, (
      _pve,
      _station('medstation'),
      const ProgressInteger(2),
    ));
    for (final level in [-1, 4]) {
      await h.controller.setStationLevel('medstation', level);
    }
    await h.controller.setStationLevel('missing', 0);
    expect(h.access.writes, hasLength(1));
  });

  test('not built records 0, distinct from unknown', () async {
    await h.attach();
    await h.controller.setStationLevel('library', 0);
    await h.shown(_station('library'), const ProgressInteger(0));
    expect(h.access.writes.single.$3, const ProgressInteger(0));
    expect(h.controller.value(_station('booze')), const ProgressUnset());
    expect(h.controller.canClear(_station('library')), isTrue);
    expect(h.controller.canClear(_station('booze')), isFalse);
  });

  test('search finds a task and sets it finished by hand', () async {
    await h.attach();
    expect(h.controller.searchTasks('  DeBuT  ').map((t) => t.id), ['debut']);
    expect(h.controller.searchTasks(' '), isEmpty);
    await h.controller.setTaskState('debut', ProgressTaskStatus.finished);
    await h.shown(
      _task('debut'),
      const ProgressTaskState(ProgressTaskStatus.finished),
    );
    expect(h.controller.sourceLabel(_task('debut')), 'Set by hand');
    await h.controller.setTaskState('debut', null);
    expect(h.access.writes.last.$3, const ProgressUnset());
    await h.shown(_task('debut'), const ProgressUnset());
  });

  test('search with no match lists nothing', () async {
    await h.attach();
    expect(h.controller.searchTasks('no such task'), isEmpty);
    expect(h.controller.searchTruncated('no such task'), isFalse);
    expect(h.access.writes, isEmpty);
  });

  test('task search is case insensitive, ordered and capped at 50', () async {
    h.catalog.snapshot = _snapshot(_pve, _catalog(extraTasks: 52));
    await h.attach();
    final matches = h.controller.searchTasks('  SHARED TASK  ');
    expect(matches.map((t) => t.id), [for (var i = 0; i < 50; i++) 'task-$i']);
    expect(h.controller.searchTruncated('shared task'), isTrue);
    expect(h.controller.searchTruncated('debut'), isFalse);
    expect(h.controller.searchTruncated('  '), isFalse);
  });

  test('clear records unset and reads unknown', () async {
    h.access.seed(_pve, _level, const ProgressInteger(34));
    await h.attach();
    expect(h.controller.canClear(_level), isTrue);
    await h.controller.clear(_level);
    await h.shown(_level, const ProgressUnset());
    expect(h.access.writes.single, (_pve, _level, const ProgressUnset()));
    expect(h.controller.sourceLabel(_level), isNull);
    expect(h.controller.canClear(_level), isFalse);
  });

  test('clear is disabled for an unknown value', () async {
    await h.attach();
    expect(h.controller.canClear(_level), isFalse);
    expect(h.controller.actionLabel(_level), isNull);
    expect(h.controller.sourceLabel(_level), isNull);
    await h.controller.clear(_level);
    expect(h.access.writes, isEmpty);
  });

  test('undo after redo restores the earlier value and offers redo', () async {
    h.access.seed(_pve, _level, const ProgressInteger(30));
    final edit = h.access.seed(_pve, _level, const ProgressInteger(34));
    await h.attach();
    expect(h.controller.actionLabel(_level), 'Undo');
    await h.controller.undoOrRedo(_level);
    await h.shown(_level, const ProgressInteger(30));
    final firstUndo = h.access.heads[_pve]![_level]!;
    expect(h.access.controls.last, (
      'undo',
      _pve,
      edit.scope.cycleId,
      edit.eventId,
    ));
    expect(h.controller.actionLabel(_level), 'Redo');
    await h.controller.undoOrRedo(_level);
    await h.shown(_level, const ProgressInteger(34));
    final redo = h.access.heads[_pve]![_level]!;
    expect(h.access.controls.last, (
      'redo',
      _pve,
      edit.scope.cycleId,
      firstUndo.eventId,
    ));
    expect(redo.undoOf, isNull);
    expect(h.controller.actionLabel(_level), 'Undo');
    await h.controller.undoOrRedo(_level);
    await h.shown(_level, const ProgressInteger(30));
    expect(h.access.controls.last, (
      'undo',
      _pve,
      edit.scope.cycleId,
      redo.eventId,
    ));
    expect(h.controller.actionLabel(_level), 'Redo');
  });

  test('no undo or redo for a log winner', () async {
    h.access.seed(
      _pve,
      _task('debut'),
      const ProgressTaskState(ProgressTaskStatus.finished),
      source: ProgressSource.log,
    );
    await h.attach();
    expect(h.controller.sourceLabel(_task('debut')), 'From game logs');
    expect(h.controller.actionLabel(_task('debut')), isNull);
    await h.controller.undoOrRedo(_task('debut'));
    expect(h.access.controls, isEmpty);
  });

  test(
    'storage failure is shown beside the value and nothing changes',
    () async {
      h.access.seed(_pve, _level, const ProgressInteger(30));
      await h.attach();
      h.access.nextWriteFailure = const ProgressStorageFailure('disk failed');
      await h.controller.setLevel('34');
      expect(h.controller.value(_level), const ProgressInteger(30));
      expect(h.controller.failure(_level), contains('disk failed'));
      expect(h.controller.failure(_faction), isNull);
      expect(h.access.heads[_pve]![_level]!.value, const ProgressInteger(30));
      await h.controller.setLevel('35');
      expect(h.controller.failure(_level), isNull);
      await h.shown(_level, const ProgressInteger(35));
    },
  );

  test('pending state is per value and rejects duplicate actions', () async {
    await h.attach();
    h.access.holdWrite = Completer<void>();
    final first = h.controller.setLevel('34');
    expect(h.controller.pending(_level), isTrue);
    expect(h.controller.pending(_faction), isFalse);
    await h.controller.setLevel('35');
    final faction = h.controller.setFaction('bear');
    expect(h.controller.pending(_faction), isTrue);
    expect(h.access.writes.map((w) => w.$2), [_level, _faction]);
    h.access.holdWrite!.complete();
    await Future.wait([first, faction]);
    expect(h.controller.pending(_level), isFalse);
    expect(h.controller.pending(_faction), isFalse);
  });

  test('a successful refresh clears an existing row failure', () async {
    await h.attach();
    h.access.nextWriteFailure = const ProgressStorageFailure('disk failed');
    await h.controller.setLevel('34');
    expect(h.controller.failure(_level), contains('disk failed'));
    h.access.seed(
      _pve,
      _faction,
      const ProgressText('usec'),
      source: ProgressSource.log,
    );
    h.access.signal(revision: true);
    await h.shown(_faction, const ProgressText('usec'));
    expect(h.controller.failure(_level), isNull);
  });

  test('a read started before a row failure does not erase it', () async {
    await h.attach();
    h.access.seed(
      _pve,
      _faction,
      const ProgressText('usec'),
      source: ProgressSource.log,
    );
    h.access.holdRead = Completer<void>();
    h.access.signal(revision: true);
    h.access.nextWriteFailure = const ProgressStorageFailure('new failure');
    await h.controller.setLevel('34');
    expect(h.controller.failure(_level), contains('new failure'));
    final gate = h.access.holdRead!;
    h.access.holdRead = null;
    gate.complete();
    await h.shown(_faction, const ProgressText('usec'));
    expect(h.controller.failure(_level), contains('new failure'));
  });

  test(
    'a read failure disables entry and a later successful read recovers',
    () async {
      h.access.nextReadFailure = const ProgressStorageFailure('read failed');
      h.controller.attach();
      await _until(h.controller, () => h.controller.disabledReason != null);
      expect(h.controller.disabledReason, contains('read failed'));
      await h.controller.setLevel('34');
      expect(h.access.writes, isEmpty);
      h.access.seed(_pve, _level, const ProgressInteger(30));
      h.access.signal(revision: true);
      await h.shown(_level, const ProgressInteger(30));
      expect(h.controller.disabledReason, isNull);
      await h.controller.setLevel('34');
      expect(h.access.writes.single.$3, const ProgressInteger(34));
    },
  );

  test('no active wipe reads unknown and still allows a first entry', () async {
    h.access.wipes.remove(_pve);
    h.controller.attach();
    await _until(
      h.controller,
      () => h.access.reads.isNotEmpty && !h.controller.loading,
    );
    expect(h.controller.hasWipe, isFalse);
    expect(h.controller.value(_level), const ProgressUnset());
    expect(h.controller.disabledReason, isNull);
    await h.controller.setLevel('34');
    await h.shown(_level, const ProgressInteger(34));
    expect(h.controller.hasWipe, isTrue);
    expect(h.access.writes.single, (_pve, _level, const ProgressInteger(34)));
  });

  test('unavailable wipe disables entry with its reason', () async {
    h.access.unavailableModes.add(_pve);
    h.controller.attach();
    expect(h.controller.disabledReason, isNotNull);
    await h.controller.setLevel('34');
    expect(h.access.writes, isEmpty);
  });

  test('failed initial load disables entry for every mode', () async {
    h.access.loaded = false;
    h.access.loadError = 'cannot load device';
    h.controller.attach();
    expect(h.controller.disabledReason, isNotNull);
    await h.controller.setLevel('34');
    h.mode.change(_pvp);
    expect(h.controller.disabledReason, isNotNull);
    await h.controller.setLevel('35');
    expect(h.access.writes, isEmpty);
  });

  test('a progress revision change re-reads while shown', () async {
    await h.attach();
    final count = h.access.reads.length;
    h.access.signal();
    h.catalog.changed();
    h.mode.unchanged();
    expect(h.access.reads, hasLength(count));
    h.access.seed(
      _pve,
      _task('debut'),
      const ProgressTaskState(ProgressTaskStatus.finished),
      source: ProgressSource.log,
    );
    h.access.signal(revision: true);
    await h.shown(
      _task('debut'),
      const ProgressTaskState(ProgressTaskStatus.finished),
    );
    expect(h.controller.sourceLabel(_task('debut')), 'From game logs');
    expect(h.access.reads, hasLength(count + 1));
    h.controller.detach();
    expect(h.controller.winners, isEmpty);
    expect(h.controller.scope, isNull);
    h.access.signal(revision: true);
    expect(h.access.reads, hasLength(count + 1));
  });

  test(
    'catalog changes trigger reads but ordinary notifications do not',
    () async {
      await h.attach();
      final count = h.access.reads.length;
      h.catalog.changed();
      expect(h.access.reads, hasLength(count));
      h.catalog.snapshot = _snapshot(_pve, _catalog(extraTasks: 1));
      h.catalog.changed();
      await _until(
        h.controller,
        () => h.controller.searchTasks('shared').isNotEmpty,
      );
      expect(h.access.reads, hasLength(count + 1));
    },
  );

  test('one read in flight coalesces changes into one dirty re-read', () async {
    h.access.holdRead = Completer<void>();
    h.controller.attach();
    expect(h.access.reads, [_pve]);
    h.access.seed(_pve, _level, const ProgressInteger(40));
    h.access.signal(revision: true);
    h.access.signal(revision: true);
    h.access.signal(revision: true);
    expect(h.access.reads, [_pve]);
    final gate = h.access.holdRead!;
    h.access.holdRead = null;
    gate.complete();
    await h.shown(_level, const ProgressInteger(40));
    expect(h.access.reads, [_pve, _pve]);
  });

  test(
    'a detached in-flight read cannot publish its stale projection',
    () async {
      h.access.seed(_pve, _level, const ProgressInteger(10));
      h.access.holdRead = Completer<void>();
      final observed = <ProgressValue>[];
      void record() => observed.add(h.controller.value(_level));
      h.controller.addListener(record);
      h.controller.attach();
      expect(h.access.reads, [_pve]);
      h.controller.detach();
      h.access.seed(_pve, _level, const ProgressInteger(20));
      h.controller.attach();
      final gate = h.access.holdRead!;
      h.access.holdRead = null;
      gate.complete();
      await h.shown(_level, const ProgressInteger(20));
      expect(observed, isNot(contains(const ProgressInteger(10))));
      h.controller.removeListener(record);
    },
  );

  test('a read from the previous mode cannot replace the new mode', () async {
    h.access.seed(_pve, _level, const ProgressInteger(10));
    h.access.seed(_pvp, _level, const ProgressInteger(20));
    h.access.holdRead = Completer<void>();
    final observed = <ProgressValue>[];
    void record() {
      if (h.controller.mode == _pvp) observed.add(h.controller.value(_level));
    }

    h.controller.addListener(record);
    h.controller.attach();
    h.mode.change(_pvp);
    final gate = h.access.holdRead!;
    h.access.holdRead = null;
    gate.complete();
    await h.shown(_level, const ProgressInteger(20));
    expect(h.controller.mode, _pvp);
    expect(observed, isNot(contains(const ProgressInteger(10))));
    h.controller.removeListener(record);
  });

  test('a new wipe shows every value unknown', () async {
    h.access.seed(_pve, _level, const ProgressInteger(34));
    h.access.seed(
      _pve,
      _task('debut'),
      const ProgressTaskState(ProgressTaskStatus.finished),
    );
    await h.attach();
    h.access.wipes[_pve] = ProgressWipe(
      mode: _pve,
      cycleId: 'new-cycle',
      startDate: DateTime(2026, 2, 1),
      lastFolder: null,
      updatedAtMs: 1,
    );
    h.access.heads[_pve]!.clear();
    h.access.signal(revision: true);
    await _until(
      h.controller,
      () => h.controller.scope?.cycleId == 'new-cycle',
    );
    expect(h.controller.value(_level), const ProgressUnset());
    expect(h.controller.value(_task('debut')), const ProgressUnset());
    expect(h.controller.winners, isEmpty);
  });

  test('write submitted for PvE lands in PvE after a mode switch', () async {
    h.access.seed(_pvp, _level, const ProgressInteger(20));
    await h.attach();
    h.access.holdWrite = Completer<void>();
    final write = h.controller.setLevel('34');
    expect(h.controller.pending(_level), isTrue);
    h.mode.change(_pvp);
    await h.shown(_level, const ProgressInteger(20));
    expect(h.controller.mode, _pvp);
    expect(h.controller.pending(_level), isFalse);
    h.access.holdWrite!.complete();
    await write;
    expect(h.access.writes.single.$1, _pve);
    expect(h.access.heads[_pve]![_level]!.value, const ProgressInteger(34));
    expect(h.access.heads[_pvp]![_level]!.value, const ProgressInteger(20));
    expect(h.controller.value(_level), const ProgressInteger(20));
    h.mode.change(_pve);
    await h.shown(_level, const ProgressInteger(34));
  });

  group('objective entries', () {
    test('ticking a single objective records completion true', () async {
      await h.attach();
      await h.controller.setObjectiveComplete('single', true);
      expect(h.access.writes.single, (
        _pve,
        _objectiveComplete('single'),
        const ProgressBoolean(true),
      ));
      await h.shown(_objectiveComplete('single'), const ProgressBoolean(true));
      expect(
        h.controller.objectiveTarget('single'),
        _objectiveComplete('single'),
      );
      await h.controller.setObjectiveComplete('single', false);
      expect(h.access.writes.last.$3, const ProgressBoolean(false));
    });

    test(
      'an objective with count 1 or a fractional count is not a counter',
      () async {
        await h.attach();
        expect(h.controller.objectiveTarget('one'), _objectiveComplete('one'));
        expect(
          h.controller.objectiveTarget('fraction'),
          _objectiveComplete('fraction'),
        );
        await h.controller.stepObjectiveCount('one', 1);
        await h.controller.setObjectiveCount('fraction', 1);
        expect(h.access.writes, isEmpty);
        await h.controller.setObjectiveComplete('one', true);
        expect(h.access.writes.single.$2, _objectiveComplete('one'));
      },
    );

    test(
      'plus at target minus one records the target and disables plus',
      () async {
        h.access.seed(
          _pve,
          _objectiveCount('counter'),
          const ProgressInteger(4),
        );
        await h.attach();
        expect(h.controller.canStepObjective('counter', 1), isTrue);
        await h.controller.stepObjectiveCount('counter', 1);
        expect(h.access.writes.single, (
          _pve,
          _objectiveCount('counter'),
          const ProgressInteger(5),
        ));
        await h.shown(_objectiveCount('counter'), const ProgressInteger(5));
        expect(h.controller.canStepObjective('counter', 1), isFalse);
        await h.controller.stepObjectiveCount('counter', 1);
        expect(h.access.writes, hasLength(1));
      },
    );

    test('ticking a counter objective records the target count', () async {
      h.access.seed(_pve, _objectiveCount('counter'), const ProgressInteger(2));
      await h.attach();
      await h.controller.setObjectiveComplete('counter', true);
      expect(h.access.writes.single, (
        _pve,
        _objectiveCount('counter'),
        const ProgressInteger(5),
      ));
      await h.shown(_objectiveCount('counter'), const ProgressInteger(5));
      await h.controller.setObjectiveComplete('counter', false);
      expect(h.access.writes, hasLength(1));
    });

    test('a counter value is bounded by zero and its target', () async {
      await h.attach();
      await h.controller.setObjectiveCount('counter', 3);
      expect(h.access.writes.single.$3, const ProgressInteger(3));
      await h.shown(_objectiveCount('counter'), const ProgressInteger(3));
      await h.controller.setObjectiveCount('counter', 6);
      await h.controller.setObjectiveCount('counter', -1);
      await h.controller.setObjectiveCount('single', 1);
      await h.controller.setObjectiveCount('missing', 1);
      expect(h.access.writes, hasLength(1));
      expect(h.controller.failure(_objectiveCount('counter')), isNotNull);
    });

    test('minus at zero is disabled and records nothing', () async {
      await h.attach();
      expect(h.controller.canStepObjective('counter', -1), isFalse);
      expect(h.controller.canStepObjective('counter', 1), isTrue);
      await h.controller.stepObjectiveCount('counter', -1);
      expect(h.access.writes, isEmpty);
    });

    test('ticking the last objective records no task-state event', () async {
      h.access.seed(
        _pve,
        _task('quest'),
        const ProgressTaskState(ProgressTaskStatus.started),
        source: ProgressSource.log,
      );
      await h.attach();
      await h.controller.setObjectiveComplete('single', true);
      await h.shown(_objectiveComplete('single'), const ProgressBoolean(true));
      await h.controller.setObjectiveComplete('counter', true);
      await h.shown(_objectiveCount('counter'), const ProgressInteger(5));
      expect(
        h.access.writes.map((w) => w.$2.kind),
        everyElement(ProgressEntityKind.objective),
      );
      expect(
        h.controller.value(_task('quest')),
        const ProgressTaskState(ProgressTaskStatus.started),
      );
    });

    test('undo after a plus step restores the count and offers redo', () async {
      h.access.seed(_pve, _objectiveCount('counter'), const ProgressInteger(2));
      await h.attach();
      await h.controller.stepObjectiveCount('counter', 1);
      await h.shown(_objectiveCount('counter'), const ProgressInteger(3));
      final target = h.controller.objectiveTarget('counter')!;
      expect(h.controller.actionLabel(target), 'Undo');
      await h.controller.undoOrRedo(target);
      await h.shown(_objectiveCount('counter'), const ProgressInteger(2));
      expect(h.access.controls.single.$1, 'undo');
      expect(h.controller.actionLabel(target), 'Redo');
    });

    test('an objective storage failure keeps the previous value and shows the reason', () async {
      h.access.seed(_pve, _objectiveCount('counter'), const ProgressInteger(2));
      await h.attach();
      h.access.nextWriteFailure = const ProgressStorageFailure('disk failed');
      await h.controller.stepObjectiveCount('counter', 1);
      final target = _objectiveCount('counter');
      expect(h.controller.value(target), const ProgressInteger(2));
      expect(h.controller.failure(target), contains('disk failed'));
      expect(h.access.heads[_pve]![target]!.value, const ProgressInteger(2));
    });

    test('a mode switch re-reads quest progress for the new mode', () async {
      h.access.seed(_pve, _objectiveCount('counter'), const ProgressInteger(2));
      h.access.seed(_pvp, _objectiveCount('counter'), const ProgressInteger(4));
      await h.attach();
      expect(
        h.controller.value(_objectiveCount('counter')),
        const ProgressInteger(2),
      );
      h.mode.change(_pvp);
      await h.shown(_objectiveCount('counter'), const ProgressInteger(4));
      expect(h.access.reads.last, _pvp);
    });

    test('a second plus while the post-append read is pending is ignored and two plus clicks from 2 end at 4', () async {
      final count = _objectiveCount('counter');
      h.access.seed(_pve, count, const ProgressInteger(2));
      await h.attach();
      h.access.holdRead = Completer<void>();
      await h.controller.stepObjectiveCount('counter', 1);
      expect(h.access.writes, hasLength(1));
      expect(h.controller.pending(count), isTrue);
      expect(h.controller.canStepObjective('counter', 1), isFalse);
      await h.controller.stepObjectiveCount('counter', 1);
      expect(h.access.writes, hasLength(1));
      final gate = h.access.holdRead!;
      h.access.holdRead = null;
      gate.complete();
      await h.shown(count, const ProgressInteger(3));
      expect(h.controller.pending(count), isFalse);
      await h.controller.stepObjectiveCount('counter', 1);
      expect(h.access.writes.map((w) => w.$3), [
        const ProgressInteger(3),
        const ProgressInteger(4),
      ]);
      await h.shown(count, const ProgressInteger(4));
    });

    test('a failed objective append releases the lock at once', () async {
      final count = _objectiveCount('counter');
      await h.attach();
      h.access.holdRead = Completer<void>();
      h.access.nextWriteFailure = const ProgressStorageFailure('disk failed');
      await h.controller.stepObjectiveCount('counter', 1);
      expect(h.controller.pending(count), isFalse);
      await h.controller.stepObjectiveCount('counter', 1);
      expect(h.access.writes, hasLength(2));
      final gate = h.access.holdRead!;
      h.access.holdRead = null;
      gate.complete();
    });

    test(
      'a read that started before the append does not release the lock',
      () async {
        final count = _objectiveCount('counter');
        await h.attach();
        h.access.holdRead = Completer<void>();
        h.access.signal(revision: true);
        final early = h.access.holdRead!;
        h.access.holdRead = null;
        await h.controller.stepObjectiveCount('counter', 1);
        expect(h.controller.pending(count), isTrue);
        early.complete();
        await h.shown(count, const ProgressInteger(1));
        expect(h.controller.pending(count), isFalse);
      },
    );
  });
}

void _writeFenceTests() {
  const started = ProgressTaskStatus.started;
  const finished = ProgressTaskStatus.finished;
  final task = _task('debut');

  late _WriteRace h;
  group('fenced quest writes', () {
    setUp(() => h = _WriteRace());
    tearDown(() => h.close());

    test('manual-progress: Wipe changed before a fenced entry', () async {
      await h.start();
      final fence = h.manual.writeFence();
      final read = h.store.holdRead();
      final switchWipe = h.newWipe();
      await read.entered.future;
      final nextScope = h.log.wipes[_pvp]!.scope;
      expect(nextScope.cycleId, isNot(fence.cycleId));
      expect(h.manual.projectionCurrent, isFalse);
      for (final retry in [false, true]) {
        expect(
          await h.manual.setTaskState(
            'debut',
            finished,
            fence: fence,
            retry: retry,
          ),
          isA<ProgressWriteDropped>(),
        );
      }
      expect(h.manual.pending(task), isFalse);
      expect(h.manual.failure(task), isNull);
      read.release();
      await switchWipe;
      expect(await h.events(fence.scope), isEmpty);
      expect(await h.events(h.manual.writeFence().scope), isEmpty);
    });

    test('manual-progress: Wipe changed while the entry was queued', () async {
      await h.start();
      final fence = h.manual.writeFence();
      final (gate, earlier) = await h.blockQueue();
      final switchWipe = h.newWipe();
      final mark = h.manual.setTaskState('debut', finished, fence: fence);
      expect(h.manual.pending(task), isTrue);
      gate.release();
      await earlier;
      await switchWipe;
      expect(await mark, isA<ProgressWriteDropped>());
      expect(h.manual.failure(task), isNull);
      expect(await h.events(fence.scope), hasLength(1));
      expect(await h.events(h.manual.writeFence().scope), isEmpty);
    });

    test('manual-progress: Mode changed while the entry was queued', () async {
      await h.start();
      for (final roundTrip in [false, true]) {
        final fence = h.manual.writeFence();
        final (gate, earlier) = await h.blockQueue();
        final mark = h.manual.setTaskState('debut', finished, fence: fence);
        expect(h.manual.pending(task), isTrue);
        h.changeMode(_pve);
        if (roundTrip) h.changeMode(_pvp);
        gate.release();
        await earlier;
        expect(await mark, isA<ProgressWriteDropped>());
        h.changeMode(_pvp);
        await h.projected(() => h.manual.projectionCurrent);
        expect(h.manual.failure(task), isNull);
        expect(h.manual.pending(task), isFalse);
        expect(h.log.wipes[_pve], isNull);
        expect(
          (await h.events(fence.scope)).map((event) => event.target),
          roundTrip ? [_level, _level] : [_level],
        );
      }
    });

    for (final undo in [true, false]) {
      test(
        'queued ${undo ? 'undo' : 'redo'} drops after a mode round trip',
        () async {
          await h.start();
          await h.mark(started);
          if (!undo) {
            expect(await h.manual.undoOrRedo(task), isA<ProgressWritten>());
            await h.projected(() => h.manual.actionLabel(task) == 'Redo');
          }
          final shown = h.shownChange(task);
          expect(shown.undo, undo);
          final (gate, earlier) = await h.blockQueue();
          final outcome = h.manual.undoOrRedo(task, shown: shown);
          expect(h.manual.pending(task), isTrue);
          h.changeMode(_pve);
          h.changeMode(_pvp);
          gate.release();
          await earlier;
          expect(await outcome, isA<ProgressWriteDropped>());
          expect(h.manual.failure(task), isNull);
          expect(
            (await h.events(shown.fence.scope))
                .where((event) => event.target == task),
            hasLength(undo ? 1 : 2),
          );
        },
      );
    }

    test('manual-progress: Fenced undo of a replaced record', () async {
      await h.start();
      await h.mark(started);
      final shown = h.shownChange(task);
      final gate = h.store.holdAppend();
      final replacement = h.log.appendManual(
        _pvp,
        task,
        const ProgressTaskState(finished),
      );
      await gate.entered.future;
      final undo = h.manual.undoOrRedo(task, shown: shown);
      expect(h.manual.pending(task), isTrue);
      gate.release();
      final event = h.success(await replacement);
      final failure = await undo as ProgressWriteFailed;
      expect(failure.kind, FailureKind.conflict);
      expect(failure.scope, shown.fence.scope);
      await h.projected(() => h.manual.winners[task]?.eventId == event.eventId);
      expect(h.manual.winners[task], event);
      expect(await h.events(shown.fence.scope), hasLength(2));
    });

    test('a visible Undo does not act on a replacement Redo', () async {
      await h.start();
      await h.mark(started);
      final shown = h.shownChange(task);
      expect(await h.manual.undoOrRedo(task), isA<ProgressWritten>());
      await h.projected(() => h.manual.actionLabel(task) == 'Redo');
      expect(
        await h.manual.undoOrRedo(task, shown: shown),
        isA<ProgressWriteDropped>(),
      );
      expect(await h.events(shown.fence.scope), hasLength(2));
    });

    for (final reason in [
      const ProgressBusy(),
      const ProgressStorageFailure('disk fault'),
    ]) {
      test('undo preserves the ${reason.runtimeType} reason', () async {
        await h.start();
        await h.mark(started);
        h.store.undoFailure = reason;
        final shown = h.shownChange(task);
        final failed = await h.manual.undoOrRedo(
          task,
          shown: shown,
        ) as ProgressWriteFailed;
        expect(failed.kind, FailureKind.storage);
        expect(
          failed.message,
          reason is ProgressBusy ? 'Local progress is busy.' : 'disk fault',
        );
        expect(h.manual.actionLabel(task), 'Undo');
        expect(await h.events(shown.fence.scope), hasLength(1));
        expect(
          await h.manual.undoOrRedo(task, shown: shown),
          isA<ProgressWritten>(),
        );
      });
    }

    test('manual-progress: First fenced entry with no wipe', () async {
      await h.start(mode: GameMode.seasonal, createWipe: false);
      final fence = h.manual.writeFence();
      expect(fence.cycleId, isNull);
      final outcome = await h.manual.setTaskState(
        'debut',
        started,
        fence: fence,
      ) as ProgressWritten;
      final wipe = h.log.wipes[GameMode.seasonal]!;
      expect(outcome.scope, wipe.scope);
      final event = (await h.events(h.manual.writeFence().scope)).single;
      expect(event.scope, wipe.scope);
      expect(event.value, const ProgressTaskState(started));
    });

    test('manual-progress: Wipe created but the entry failed', () async {
      await h.start(mode: GameMode.seasonal, createWipe: false);
      final fence = h.manual.writeFence();
      final read = h.store.holdRead();
      h.store.appendFailure = (_) => const ProgressStorageFailure('disk fault');
      final failed = await h.manual.setTaskState(
        'debut',
        started,
        fence: fence,
      ) as ProgressWriteFailed;
      await read.entered.future;
      expect(h.manual.projectionCurrent, isFalse);
      expect(failed.scope.cycleId, h.log.wipes[GameMode.seasonal]!.cycleId);
      expect(failed.scope.modeEpoch, fence.modeEpoch);
      expect(h.manual.failure(task), 'disk fault');
      final retryFence = h.manual.writeFence(failed.scope);
      final retry = h.manual.setTaskState(
        'debut',
        started,
        fence: retryFence,
        retry: true,
      );
      expect(h.manual.pending(task), isTrue);
      read.release();
      expect(await retry, isA<ProgressWritten>());
      expect(
        (await h.events(retryFence.scope)).single.value,
        const ProgressTaskState(started),
      );
      await h.newWipe();
      expect(
        await h.manual.setTaskState(
          'debut',
          started,
          fence: retryFence,
          retry: true,
        ),
        isA<ProgressWriteDropped>(),
      );
      expect(await h.events(h.manual.writeFence().scope), isEmpty);
    });

    test(
      'a failed first append can make the created wipe unavailable',
      () async {
        await h.start(createWipe: false);
        h.store.appendFailure = (scope) =>
            ProgressUnavailable(scope: scope, reason: 'damaged history');
        final outcome = await h.manual.setTaskState(
          'debut',
          started,
          fence: h.manual.writeFence(),
        ) as ProgressWriteFailed;
        expect(outcome.kind, FailureKind.storage);
        expect(outcome.message, 'damaged history');
        expect(h.manual.disabledReason, 'This wipe cannot be read.');
        final retry = h.manual.writeFence(outcome.scope);
        expect(
          await h.manual.setTaskState(
            'debut',
            started,
            fence: retry,
            retry: true,
          ),
          isA<ProgressWriteDropped>(),
        );
        expect(await h.events(outcome.scope), isEmpty);
      },
    );

    test(
      'manual-progress: Fenced first entry whose wipe creation fails',
      () async {
        await h.start(mode: GameMode.seasonal, createWipe: false);
        final fence = h.manual.writeFence();
        h.store.createFailure = const ProgressStorageFailure(
          'cannot create a wipe',
        );
        final outcome = await h.manual.setTaskState(
          'debut',
          started,
          fence: fence,
        ) as ProgressWriteFailed;
        expect(outcome.scope, fence.scope);
        expect(h.log.wipes[GameMode.seasonal], isNull);
        expect(await h.cycles(GameMode.seasonal), isEmpty);
        final retry = h.manual.writeFence(outcome.scope);
        expect(
          await h.manual.setTaskState(
            'debut',
            started,
            fence: retry,
            retry: true,
          ),
          isA<ProgressWritten>(),
        );
        expect(await h.cycles(GameMode.seasonal), hasLength(1));
        expect(await h.events(h.manual.writeFence().scope), hasLength(1));
      },
    );

    test('manual-progress: Entry finished after a mode round trip', () async {
      await h.start();
      for (final shouldFail in [true, false]) {
        final fence = h.manual.writeFence();
        final gate = h.store.holdAppend();
        final mark = h.manual.setTaskState('debut', started, fence: fence);
        await gate.entered.future;
        h.changeMode(_pve);
        h.changeMode(_pvp);
        if (shouldFail) {
          h.store.appendFailure = (_) =>
              const ProgressStorageFailure('late failure');
        }
        gate.release();
        final outcome = await mark;
        expect(h.manual.pending(task), isFalse);
        expect(h.manual.failure(task), isNull);
        if (shouldFail) {
          final failed = outcome as ProgressWriteFailed;
          expect(failed.scope, fence.scope);
          expect(
            await h.manual.setTaskState(
              'debut',
              started,
              fence: h.manual.writeFence(failed.scope),
              retry: true,
            ),
            isA<ProgressWriteDropped>(),
          );
          expect(await h.events(fence.scope), isEmpty);
        } else {
          expect(outcome, isA<ProgressWritten>());
          expect(await h.events(fence.scope), hasLength(1));
        }
        await h.projected(() => h.manual.projectionCurrent);
      }
    });

    test(
      'a late failure after switching mode is not shown on returning',
      () async {
        await h.start();
        final fence = h.manual.writeFence();
        final gate = h.store.holdAppend();
        final mark = h.manual.setTaskState('debut', started, fence: fence);
        await gate.entered.future;
        h.changeMode(_pve);
        h.store.appendFailure = (_) =>
            const ProgressStorageFailure('old failure');
        gate.release();
        expect(await mark, isA<ProgressWriteFailed>());
        h.changeMode(_pvp);
        expect(h.manual.failure(task), isNull);
        expect(await h.events(fence.scope), isEmpty);
      },
    );

    test('manual-progress: Entry without a fence', () async {
      await h.start();
      final fence = h.manual.writeFence();
      expect(
        await h.manual.setTaskState('debut', finished),
        isA<ProgressWritten>(),
      );
      await h.projected(
        () => h.manual.value(task) == const ProgressTaskState(finished),
      );
      expect(
        (await h.events(fence.scope)).single.value,
        const ProgressTaskState(finished),
      );
      expect(await h.manual.undoOrRedo(task), isA<ProgressWritten>());
      await h.projected(() => h.manual.actionLabel(task) == 'Redo');
      expect(h.manual.value(task), const ProgressUnset());
      expect(await h.events(fence.scope), hasLength(2));
    });
  });
}

class _Gate {
  final entered = Completer<void>();
  final _release = Completer<void>();

  Future<void> wait() {
    entered.complete();
    return _release.future;
  }

  void release() {
    if (!_release.isCompleted) _release.complete();
  }
}

class _WriteRaceStore extends BlackgridDatabase {
  _WriteRaceStore(DateTime Function() clock)
    : super(NativeDatabase.memory(), progressClock: clock);

  final _gates = <_Gate>[];
  _Gate? _appendGate;
  _Gate? _readGate;
  ProgressStoreFailure? createFailure;
  ProgressStoreFailure Function(ProgressScope)? appendFailure;
  ProgressStoreFailure? undoFailure;

  _Gate holdAppend() => _appendGate = _newGate();
  _Gate holdRead() => _readGate = _newGate();

  _Gate _newGate() {
    final gate = _Gate();
    _gates.add(gate);
    return gate;
  }

  void releaseGates() {
    for (final gate in _gates) {
      gate.release();
    }
  }

  @override
  Future<ProgressResult<ProgressCycle>> createProgressCycle(
    GameMode mode,
  ) async {
    final failure = createFailure;
    createFailure = null;
    return failure == null
        ? super.createProgressCycle(mode)
        : ProgressFailure(failure);
  }

  @override
  Future<ProgressResult<ProgressAppendResult>> appendProgressEvents(
    ProgressScope scope,
    Iterable<ProgressEvent> events,
  ) async {
    final gate = _appendGate;
    _appendGate = null;
    if (gate != null) await gate.wait();
    final failure = appendFailure;
    appendFailure = null;
    return failure == null
        ? super.appendProgressEvents(scope, events)
        : ProgressFailure(failure(scope));
  }

  @override
  Future<ProgressResult<ProgressCurrentPage>> readProgressCurrent(
    ProgressScope scope, {
    int limit = progressPageLimit,
    ProgressCurrentCursor? cursor,
  }) async {
    final gate = _readGate;
    _readGate = null;
    if (gate != null) await gate.wait();
    return super.readProgressCurrent(scope, limit: limit, cursor: cursor);
  }

  @override
  Future<ProgressResult<ProgressEvent>> undoProgress(
    ProgressScope scope, {
    required String targetEventId,
    required String requestEventId,
    QuestStateAlias? questAlias,
  }) async {
    final failure = undoFailure;
    undoFailure = null;
    return failure == null
        ? super.undoProgress(
            scope,
            targetEventId: targetEventId,
            requestEventId: requestEventId,
            questAlias: questAlias,
          )
        : ProgressFailure(failure);
  }
}

class _WipeLifecycle extends ChangeNotifier implements TaskLogLifecycleSource {
  @override
  final state = RaidLifecycleState(
    phase: RaidPhase.inMenus,
    currentFolder: 'log_2026.11.13_10-00-00_1.3.0.0.48484',
  );

  @override
  Stream<List<TaskTransition>> get taskBatches => const Stream.empty();
}

class _WriteRace {
  final catalog = _Catalog();
  final mode = _Mode();
  final lifecycle = _WipeLifecycle();
  var _now = DateTime.utc(2026, 11, 13, 12).millisecondsSinceEpoch;
  var _id = 0;

  DateTime clock() => DateTime.fromMillisecondsSinceEpoch(++_now, isUtc: true);

  late final store = _WriteRaceStore(clock);
  late final log = TaskLogProgressController(
    store: store,
    wipeStore: store,
    lifecycle: lifecycle,
    logRoot: () => 'unused fixture root',
    folderLister: (_) async => const [],
    clock: clock,
    newId: () => 'write-${++_id}',
  );
  late final manual = ManualProgressController(
    access: log,
    catalog: catalog,
    modeChanges: mode,
    effectiveMode: () => mode.value,
  );

  Future<void> start({GameMode mode = _pvp, bool createWipe = true}) async {
    changeMode(mode);
    await log.settled;
    if (createWipe) await newWipe();
    manual.attach();
    await projected(() => manual.projectionCurrent);
  }

  Future<void> newWipe() =>
      log.startNewWipe(mode.value, DateTime(2026, 11, 13));

  void changeMode(GameMode next) {
    catalog.mode = next;
    catalog.snapshot = _snapshot(next, _catalog());
    mode.change(next);
    catalog.changed();
  }

  Future<void> projected(bool Function() condition) async {
    await _until(
      manual,
      () => condition() || manual.progressUnavailableReason != null,
    );
    expect(condition(), isTrue, reason: manual.progressUnavailableReason);
  }

  T success<T>(ProgressResult<T> result) {
    expect(result, isA<ProgressSuccess<T>>());
    return (result as ProgressSuccess<T>).value;
  }

  Future<void> mark(ProgressTaskStatus status) async {
    final outcome = await manual.setTaskState(
      'debut',
      status,
      fence: manual.writeFence(),
    );
    expect(outcome, isA<ProgressWritten>());
    await projected(
      () => manual.value(_task('debut')) == ProgressTaskState(status),
    );
  }

  ShownChange shownChange(ProgressTarget target) {
    final event = manual.winners[target]!;
    return ShownChange(
      fence: manual.writeFence(),
      eventId: event.eventId,
      undo: event.undoOf == null,
    );
  }

  Future<(_Gate, Future<ProgressResult<ProgressEvent>>)> blockQueue() async {
    final gate = store.holdAppend();
    final earlier = log.appendManual(_pvp, _level, const ProgressInteger(20));
    await gate.entered.future;
    return (gate, earlier);
  }

  Future<List<ProgressEvent>> events(WriteScope scope) async {
    return success(
      await log.enqueueProgress(
        () => store.readProgressHistory(
          ProgressScope(mode: scope.mode, cycleId: scope.cycleId!),
        ),
      ),
    ).events;
  }

  Future<List<ProgressCycle>> cycles(GameMode mode) async =>
      success(await log.enqueueProgress(() => store.listProgressCycles(mode)))
          .cycles;

  Future<void> close() async {
    store.releaseGates();
    manual.dispose();
    await log.close();
    log.dispose();
    lifecycle.dispose();
    catalog.dispose();
    mode.dispose();
    await store.close();
  }
}
