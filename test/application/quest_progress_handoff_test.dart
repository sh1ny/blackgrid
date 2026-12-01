@Timeout(Duration(minutes: 2))
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:targrid/application/alerts_controller.dart';
import 'package:targrid/application/manual_progress_controller.dart';
import 'package:targrid/application/progress_authority.dart';
import 'package:targrid/data/database.dart';
import 'package:targrid/data/quest_corrections.dart';
import 'package:targrid/domain/alerts.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:targrid/domain/decision.dart';
import 'package:targrid/domain/decision_engine.dart';
import 'package:targrid/domain/inspection_context.dart';
import 'package:targrid/domain/local_progress.dart';
import 'package:targrid/domain/local_progress_store.dart';
import 'package:targrid/domain/quest_objective_ref.dart';
import 'package:targrid/domain/raid_lifecycle.dart';
import 'package:targrid/domain/quest_state_aliases.dart';
import 'package:targrid_progress/targrid_progress.dart';
import 'package:test/test.dart';

import '../fixtures/m1/catalog/fixture.dart' show saleItem;
import '../support/alerts_support.dart';
import '../support/fake_audio_port.dart';
import '../support/quest_corrections_fixture.dart';
import '../support/quest_test_rig.dart';

const _local = 'local-quest:fixture-buttons';
const _official = 'official-buttons';
const _objective = 'official-mark';
const _title = 'FIXTURE ONLY: Count buttons';
const _trader = 'trader-fixture';
const _localCount = ProgressTarget(
  kind: ProgressEntityKind.objective,
  id: '$_local/old-objective',
  field: ProgressField.count,
);
const _officialCount = ProgressTarget(
  kind: ProgressEntityKind.objective,
  id: _objective,
  field: ProgressField.count,
);

final _observedAt = DateTime(2026, 11, 13, 10);

Future<QuestCorrectionFile> _loadActive() async => questCorrectionsFixture(
  corrections: [
    {
      'mode': 'pvp',
      'key': _local,
      'gameVersion': '0.0.0-fixture',
      'observedOn': '2000-01-01',
      'kind': 'missing',
      'title': _title,
      'traderId': _trader,
      'objectives': [
        {
          'key': 'old-objective',
          'description': 'FIXTURE ONLY: Count two buttons',
          'count': 2,
        },
      ],
    },
  ],
);

Future<QuestCorrectionFile> _loadRetired() async => questCorrectionsFixture(
  retired: [
    {'mode': 'pvp', 'key': _local, 'catalogId': _official},
  ],
);

CatalogTask _task(String id) => CatalogTask(
  id: id,
  name: _title,
  traderId: _trader,
  minPlayerLevel: 1,
  faction: TaskFaction.any,
  prerequisites: const [],
  objectives: [
    TaskObjective(id: _objective, type: ObjectiveType.mark, count: 2),
  ],
);

CatalogSnapshot _source({
  bool official = true,
  bool ambiguous = false,
  GameMode mode = GameMode.pvp,
}) => CatalogSnapshot(
  mode: mode,
  revision: 'quest-fixture',
  observedAt: _observedAt,
  items: {'item-a': saleItem(quoteAt: _observedAt)},
  traders: const {
    _trader: CatalogTrader(id: _trader, name: 'Synthetic trader'),
  },
  requirements: [
    if (official)
      ItemRequirement(
        kind: RequirementKind.task,
        sourceId: _official,
        sourceName: _title,
        id: _objective,
        itemIds: const ['item-a'],
        progressIds: const [_objective],
        count: 2,
        foundInRaid: false,
        gate: RequirementGate(
          minPlayerLevel: 1,
          faction: 'Any',
          taskStatuses: const {},
          editions: const [],
        ),
      ),
  ],
  progressCatalog: ProgressCatalog(
    tasks: [
      if (official) _task(_official),
      if (ambiguous) _task('second-title-match'),
    ],
    stations: const [],
    traders: [CatalogTraderLevels(id: _trader, name: 'Synthetic trader')],
  ),
);

T _success<T>(ProgressResult<T> result) => (result as ProgressSuccess<T>).value;

Future<QuestTestRig> _rig({bool official = true}) async {
  final rig = QuestTestRig(loadQuestCorrections: _loadActive);
  addTearDown(rig.close);
  await rig.start(_source(official: official), attach: true);
  await rig.newWipe();
  await rig.when(() => rig.manual.hasWipe && rig.manual.projectionCurrent);
  return rig;
}

ProgressEvent _state(
  QuestTestRig rig,
  String eventId,
  String taskId,
  ProgressValue value, {
  int occurredAt = 1,
  ProgressSource source = ProgressSource.manual,
  String device = 'fixture-device',
}) => ProgressEvent(
  eventId: eventId,
  deviceId: device,
  occurredAtMs: occurredAt,
  scope: rig.manual.scope!,
  source: source,
  target: questStateTarget(taskId),
  value: value,
);

Future<void> _append(QuestTestRig rig, List<ProgressEvent> events) async {
  await rig.log.enqueueProgress(() async {
    _success(
      await rig.database.appendProgressEvents(events.first.scope, events),
    );
  });
  await rig.refresh(_source());
  await rig.log.settled;
}

Future<List<ProgressEvent>> _history(
  QuestTestRig rig, [
  ProgressScope? scope,
]) => rig.log.enqueueProgress(
  () async => _success(
    await rig.database.readProgressHistory(scope ?? rig.manual.scope!),
  ).events,
);

ShownChange _shown(QuestTestRig rig) =>
    rig.quests.shownChange(_official, rig.manual.writeFence())!;

Future<void> _waitFor(QuestTestRig rig, ProgressTaskStatus? state) => rig.when(
  () =>
      rig.manual.projectionCurrent &&
      rig.quests.recordedState(_official) == state,
);

class _HeldQueue {
  final _entered = Completer<void>();
  final _released = Completer<void>();
  late final Future<void> settled;

  Future<void> enter(QuestTestRig rig, [Future<void> Function()? beforeExit]) {
    settled = rig.log.enqueueProgress(() async {
      _entered.complete();
      await _released.future;
      if (beforeExit != null) await beforeExit();
    });
    addTearDown(release);
    return _entered.future;
  }

  void release() {
    if (!_released.isCompleted) _released.complete();
  }
}

ProgressAuthority _rawAuthority(QuestTestRig rig) {
  final authority = ProgressAuthority(
    access: rig.log,
    modeChanges: rig.catalog,
    mode: () => rig.catalog.mode,
  );
  addTearDown(authority.dispose);
  return authority;
}

Future<void> _waitUntilPublished(
  ProgressAuthority authority,
  bool Function() ready,
) async {
  if (ready()) return;
  final done = Completer<void>();
  void listener() {
    if (ready() && !done.isCompleted) done.complete();
  }

  authority.addListener(listener);
  try {
    await done.future;
  } finally {
    authority.removeListener(listener);
  }
}

void main() {
  test('retired identity exposes the original state after reopening', () async {
    final directory = await Directory.systemTemp.createTemp('targrid-handoff-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File.fromUri(directory.uri.resolve('progress.sqlite'));
    QuestTestRig open(Future<QuestCorrectionFile> Function() load) =>
        QuestTestRig(
          database: BlackgridDatabase(NativeDatabase(file)),
          loadQuestCorrections: load,
        );
    final first = open(_loadActive);
    late final ProgressEvent original;
    try {
      await first.start(_source(official: false), attach: true);
      expect(first.quests.task(_local)?.name, _title);
      final written = await first.manual.setTaskState(
        _local,
        ProgressTaskStatus.finished,
      ) as ProgressWritten;
      original = (await _history(first, written.scope)).single;
      expect(original.target.id, _local);
    } finally {
      await first.close();
    }

    final reopened = open(_loadRetired);
    addTearDown(reopened.close);
    await reopened.start(_source(), attach: true);
    expect(
      reopened.quests.recordedState(_official),
      ProgressTaskStatus.finished,
    );
    expect(reopened.quests.sourceLabel(_official), 'Set by hand');
    expect(reopened.quests.task(_local), isNull);
    expect(await _history(reopened), [original]);
  });

  test(
    'newest occurrence, existing ties and explicit clears decide joined state',
    () async {
      final rig = await _rig();
      final manual = _state(
        rig,
        'manual-a',
        _local,
        const ProgressTaskState(ProgressTaskStatus.finished),
      );
      final log = _state(
        rig,
        'log-a',
        _official,
        const ProgressTaskState(ProgressTaskStatus.started),
        source: ProgressSource.log,
      );
      await _append(rig, [log, manual]);
      await _waitFor(rig, ProgressTaskStatus.started);
      expect(rig.quests.sourceLabel(_official), 'From game logs');

      final newer = _state(
        rig,
        'manual-newer',
        _local,
        const ProgressTaskState(ProgressTaskStatus.failed),
        occurredAt: 2,
      );
      final clear = _state(
        rig,
        'clear',
        _official,
        const ProgressUnset(),
        occurredAt: 2,
        device: 'z-device',
      );
      await _append(rig, [newer, clear]);
      await _waitFor(rig, null);
      expect(rig.manual.winners[questStateTarget(_official)], clear);
      expect(rig.manual.winners[questStateTarget(_local)], isNull);
    },
  );

  group('queued task edit uses the accepted id or obeys the scope fence', () {
    for (final (label, transition) in [
      ('retargets after publication', 'keep'),
      ('drops after mode changes', 'mode'),
      ('drops after the active wipe changes', 'wipe'),
    ]) {
      test(label, () async {
        final rig = await _rig(official: false);
        final scope = rig.manual.scope!;
        final gate = _HeldQueue();
        await gate.enter(rig);
        final reset = transition == 'wipe' ? rig.newWipe() : null;
        final pending = rig.manual.setTaskState(
          _local,
          ProgressTaskStatus.started,
          fence: rig.manual.writeFence(),
        );
        await rig.refresh(_source());
        if (transition == 'mode') await rig.use(GameMode.pve);
        gate.release();
        await reset;
        final result = await pending;
        final events = await _history(rig, scope);
        if (transition != 'keep') {
          expect(result, isA<ProgressWriteDropped>());
          expect(events, isEmpty);
        } else {
          expect(result, isA<ProgressWritten>());
          expect(events.single.target.id, _official);
          await _waitFor(rig, ProgressTaskStatus.started);
        }
      });
    }
  });

  test(
    'handoff leaves other modes, inactive wipes and objective registers alone',
    () async {
      final rig = await _rig();
      final old = rig.manual.scope!;
      final oldTask = _state(
        rig,
        'old-wipe',
        _local,
        const ProgressTaskState(ProgressTaskStatus.finished),
      );
      await _append(rig, [oldTask]);
      await rig.newWipe();
      await rig.when(
        () => rig.manual.projectionCurrent && rig.manual.scope != old,
      );
      expect(rig.quests.recordedState(_official), isNull);
      final current = rig.manual.scope!;
      final objective = ProgressEvent(
        eventId: 'old-objective',
        deviceId: 'fixture-device',
        occurredAtMs: 1,
        scope: current,
        source: ProgressSource.manual,
        target: _localCount,
        value: const ProgressInteger(1),
      );
      await _append(rig, [objective]);
      await rig.when(
        () => rig.manual.winners[_localCount]?.eventId == objective.eventId,
      );
      expect(rig.manual.value(_localCount), const ProgressInteger(1));
      expect(rig.manual.value(_officialCount), const ProgressUnset());
      final other = _success(
        await rig.log.appendManual(
          GameMode.pve,
          questStateTarget(_local),
          const ProgressTaskState(ProgressTaskStatus.failed),
        ),
      );
      await rig.start(_source(mode: GameMode.pve));
      await rig.when(
        () => rig.manual.projectionCurrent && rig.manual.scope == other.scope,
      );
      expect(rig.quests.recordedState(_official), isNull);
      expect(await _history(rig, other.scope), [other]);
      expect(await _history(rig, old), [oldTask]);
      expect(await _history(rig, current), [objective]);
    },
  );

  test(
    'undo and redo keep the original history across both quest keys',
    () async {
      final rig = await _rig();
      final previous = _state(
        rig,
        'previous',
        _official,
        const ProgressTaskState(ProgressTaskStatus.started),
      );
      final winner = _state(
        rig,
        'latest',
        _local,
        const ProgressTaskState(ProgressTaskStatus.finished),
        occurredAt: 2,
      );
      await _append(rig, [previous, winner]);
      await _waitFor(rig, ProgressTaskStatus.finished);
      expect(_shown(rig).undo, isTrue);
      expect(
        await rig.manual.undoOrRedo(
          questStateTarget(_official),
          shown: _shown(rig),
        ),
        isA<ProgressWritten>(),
      );
      await _waitFor(rig, ProgressTaskStatus.started);
      expect(_shown(rig).undo, isFalse);
      expect(
        await rig.manual.undoOrRedo(
          questStateTarget(_official),
          shown: _shown(rig),
        ),
        isA<ProgressWritten>(),
      );
      await _waitFor(rig, ProgressTaskStatus.finished);
      final events = await _history(rig);
      expect(events.take(2), [previous, winner]);
      expect(events[2].undoOf, winner.eventId);
      expect(events[3].undoOf, isNull);
      expect(events.skip(2).map((event) => event.target.id), [
        _official,
        _official,
      ]);
      expect(events[3].occurredAtMs, greaterThan(events[2].occurredAtMs));
    },
  );

  test('stale shown undo cannot replace a winner from the other id', () async {
    final rig = await _rig();
    final stale = _state(
      rig,
      'stale',
      _local,
      const ProgressTaskState(ProgressTaskStatus.started),
    );
    final newer = _state(
      rig,
      'newer',
      _official,
      const ProgressTaskState(ProgressTaskStatus.finished),
      occurredAt: 2,
    );
    await _append(rig, [stale]);
    await _waitFor(rig, ProgressTaskStatus.started);
    final gate = _HeldQueue();
    await gate.enter(rig, () async {
      _success(await rig.database.appendProgressEvents(newer.scope, [newer]));
    });
    final undo = rig.manual.undoOrRedo(
      questStateTarget(_official),
      shown: _shown(rig),
    );
    gate.release();
    await gate.settled;
    expect(
      await undo,
      isA<ProgressWriteFailed>().having(
        (failure) => failure.kind,
        'kind',
        FailureKind.conflict,
      ),
    );
    await _waitFor(rig, ProgressTaskStatus.finished);
    expect(await _history(rig), [stale, newer]);
  });

  group('queued undo and redo conflict when their shown pair is withdrawn', () {
    for (final undo in [true, false]) {
      test(undo ? 'undo' : 'redo', () async {
        final rig = await _rig();
        final winner = _state(
          rig,
          'old',
          _local,
          const ProgressTaskState(ProgressTaskStatus.started),
        );
        await _append(rig, [winner]);
        await _waitFor(rig, ProgressTaskStatus.started);
        if (!undo) {
          expect(
            await rig.manual.undoOrRedo(
              questStateTarget(_official),
              shown: _shown(rig),
            ),
            isA<ProgressWritten>(),
          );
          await _waitFor(rig, null);
        }
        final history = await _history(rig);
        final shown = _shown(rig);
        expect(shown.undo, undo);
        final gate = _HeldQueue();
        await gate.enter(rig);
        final action = rig.manual.undoOrRedo(
          questStateTarget(_official),
          shown: shown,
        );
        await rig.refresh(_source(ambiguous: true));
        gate.release();
        expect(
          await action,
          isA<ProgressWriteFailed>().having(
            (failure) => failure.kind,
            'kind',
            FailureKind.conflict,
          ),
        );
        expect(await _history(rig), history);
      });
    }
  });

  test(
    'quest handoff leaves the keep-sell result based on raw state',
    () async {
      final rig = await _rig();
      await _append(rig, [
        _state(
          rig,
          'provisional-done',
          _local,
          const ProgressTaskState(ProgressTaskStatus.finished),
        ),
      ]);
      await _waitFor(rig, ProgressTaskStatus.finished);
      final authority = _rawAuthority(rig);
      await _waitUntilPublished(
        authority,
        () => authority.facts?.taskState(_local) == ProgressTaskStatus.finished,
      );
      final source = rig.catalog.snapshot!;
      ItemDecision evaluate() => const DecisionEngine().evaluate(
        source.items['item-a']!,
        InspectionContext(
          mode: GameMode.pvp,
          now: rig.now,
          catalog: source,
          progress: authority.facts,
          fir: FirState.yes,
        ),
      );
      expect(evaluate().reasons.single.state, NeedState.actionable);
      await rig.manual.setTaskState(_official, ProgressTaskStatus.finished);
      await _waitUntilPublished(
        authority,
        () =>
            authority.facts?.taskState(_official) ==
            ProgressTaskStatus.finished,
      );
      expect(evaluate().reasons.single.state, NeedState.satisfied);
    },
  );

  test(
    'a provisional started state does not emit a spoken quest reminder',
    () async {
      final rig = await _rig();
      await _append(rig, [
        _state(
          rig,
          'provisional-start',
          _local,
          const ProgressTaskState(ProgressTaskStatus.started),
        ),
      ]);
      await _waitFor(rig, ProgressTaskStatus.started);
      final authority = _rawAuthority(rig);
      await _waitUntilPublished(
        authority,
        () => authority.facts?.taskState(_local) == ProgressTaskStatus.started,
      );
      final lifecycle = FakeAlertLifecycle();
      final settings = FakeAlertSettings()
        ..setOn(AlertKind.questItems, on: true);
      final maps = FakeQuestMapSource()
        ..objectives = (_) => const [QuestObjectiveRef(_official, _objective)];
      final audio = FakeAudioPort();
      addTearDown(lifecycle.dispose);
      addTearDown(settings.dispose);
      addTearDown(maps.dispose);
      final alerts = AlertsController(
        lifecycle: lifecycle,
        settings: settings,
        catalog: rig.catalog,
        progress: authority,
        audio: audio,
        clock: () => rig.now,
        questMap: maps,
      );
      addTearDown(alerts.dispose);
      lifecycle
        ..emit(QueueEnteredTransition(lifecycle.nextId(), rig.now))
        ..emit(MapKnownTransition(lifecycle.nextId(), rig.now, 'customs'));
      expect(alerts.questItemsNote, isNull);
      expect(audio.playCalls, isEmpty);

      await rig.manual.setTaskState(_official, ProgressTaskStatus.started);
      await _waitUntilPublished(
        authority,
        () =>
            authority.facts?.taskState(_official) == ProgressTaskStatus.started,
      );
      lifecycle
        ..emit(QueueEnteredTransition(lifecycle.nextId(), rig.now))
        ..emit(MapKnownTransition(lifecycle.nextId(), rig.now, 'customs'));
      expect(audio.playCalls.single.args['text'], 'Check your quest items');
    },
  );
}
