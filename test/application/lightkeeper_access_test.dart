import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:targrid/application/manual_progress_controller.dart';
import 'package:targrid/data/database.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:targrid/domain/local_progress.dart';
import 'package:targrid/domain/local_progress_store.dart';
import 'package:targrid/domain/quest_state_aliases.dart';
import 'package:targrid_progress/targrid_progress.dart';

import '../support/quest_test_rig.dart';

const _questId = 'recorded-quest';

CatalogSnapshot _snapshot([GameMode mode = GameMode.seasonal]) => questSnapshot(
  mode: mode,
  tasks: [CatalogTask(id: _questId, name: 'Recorded quest')],
);

ShownChange _shown(QuestTestRig rig) {
  final event = rig.manual.winners[playerLightkeeperAccessTarget]!;
  return ShownChange(
    fence: rig.manual.writeFence(),
    eventId: event.eventId,
    undo: event.undoOf == null,
  );
}

Future<void> _set(QuestTestRig rig, bool value) async {
  expect(
    await rig.manual.setLightkeeperAccess(
      value,
      fence: rig.manual.writeFence(),
    ),
    isA<ProgressWritten>(),
  );
  await rig.when(
    () =>
        rig.manual.value(playerLightkeeperAccessTarget) ==
        ProgressBoolean(value),
  );
}

Future<List<ProgressEvent>> _history(
  QuestTestRig rig,
  ProgressScope scope,
) async {
  final result = await rig.log.enqueueProgress(
    () => rig.database.readProgressHistory(scope),
  );
  return (result as ProgressSuccess<ProgressHistoryPage>).value.events;
}

Future<void Function()> _holdProgressQueue(QuestTestRig rig) async {
  final entered = Completer<void>();
  final release = Completer<void>();
  unawaited(
    rig.log.enqueueProgress(() async {
      entered.complete();
      await release.future;
    }),
  );
  await entered.future;
  return release.complete;
}

void main() {
  test('access survives reopening in its own mode and wipe and undo leaves quests alone', () async {
    final directory = await Directory.systemTemp.createTemp(
      'lightkeeper-access-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/progress.sqlite');
    QuestTestRig open() =>
        QuestTestRig(database: BlackgridDatabase(NativeDatabase(file)));
    final first = open();
    late final ProgressScope originalScope;
    late final String questEvent;
    try {
      await first.start(_snapshot(), attach: true);
      first.logState(_questId, ProgressTaskStatus.finished, first.now, 1);
      await first.when(
        () =>
            first.quests.recordedState(_questId) == ProgressTaskStatus.finished,
      );
      originalScope = first.manual.scope!;
      questEvent = first.manual.winners[questStateTarget(_questId)]!.eventId;
      await _set(first, true);
    } finally {
      await first.close();
    }

    final reopened = open();
    addTearDown(reopened.close);
    await reopened.start(_snapshot(), attach: true);
    expect(reopened.manual.scope, originalScope);
    expect(
      reopened.manual.value(playerLightkeeperAccessTarget),
      const ProgressBoolean(true),
    );
    expect(
      reopened.manual.winners[playerLightkeeperAccessTarget]!.source,
      ProgressSource.manual,
    );
    expect(
      reopened.quests.recordedState(_questId),
      ProgressTaskStatus.finished,
    );

    await reopened.start(_snapshot(GameMode.pve));
    await reopened.when(() => reopened.manual.projectionCurrent);
    expect(
      reopened.manual.value(playerLightkeeperAccessTarget),
      const ProgressUnset(),
    );
    await _set(reopened, false);
    final pveScope = reopened.manual.scope!;

    await reopened.use(GameMode.seasonal);
    await reopened.when(() => reopened.manual.projectionCurrent);
    expect(
      reopened.manual.value(playerLightkeeperAccessTarget),
      const ProgressBoolean(true),
    );
    expect(
      await reopened.manual.undoOrRedo(
        playerLightkeeperAccessTarget,
        shown: _shown(reopened),
      ),
      isA<ProgressWritten>(),
    );
    await reopened.when(
      () =>
          reopened.manual.value(playerLightkeeperAccessTarget) is ProgressUnset,
    );
    expect(
      reopened.quests.recordedState(_questId),
      ProgressTaskStatus.finished,
    );
    final oldHistory = await _history(reopened, originalScope);
    expect(
      oldHistory
          .where((event) => event.target.kind == ProgressEntityKind.task)
          .map((event) => event.eventId),
      [questEvent],
    );
    expect(oldHistory.map((event) => event.value), [
      const ProgressTaskState(ProgressTaskStatus.finished),
      const ProgressBoolean(true),
      const ProgressUnset(),
    ]);

    expect(
      await reopened.manual.undoOrRedo(
        playerLightkeeperAccessTarget,
        shown: _shown(reopened),
      ),
      isA<ProgressWritten>(),
    );
    await reopened.when(
      () =>
          reopened.manual.value(playerLightkeeperAccessTarget) ==
          const ProgressBoolean(true),
    );
    final originalEvents = await _history(reopened, originalScope);

    await reopened.newWipe();
    await reopened.when(() => reopened.manual.projectionCurrent);
    expect(reopened.manual.scope, isNot(originalScope));
    expect(reopened.manual.winners, isEmpty);
    expect(
      (await _history(reopened, pveScope)).single.value,
      const ProgressBoolean(false),
    );
    expect(
      (await _history(reopened, originalScope)).map((event) => event.eventId),
      originalEvents.map((event) => event.eventId),
    );
  });

  test(
    'stale access edits and undo cannot cross the displayed scope',
    () async {
      final rig = QuestTestRig();
      addTearDown(rig.close);
      await rig.start(_snapshot(), attach: true);
      await _set(rig, true);
      final scope = rig.manual.scope!;
      final shown = _shown(rig);

      final releaseUndo = await _holdProgressQueue(rig);
      final undo = rig.manual.undoOrRedo(
        playerLightkeeperAccessTarget,
        shown: shown,
      );
      try {
        expect(rig.manual.pending(playerLightkeeperAccessTarget), isTrue);
        await rig.use(GameMode.pve);
        await rig.use(GameMode.seasonal);
      } finally {
        releaseUndo();
      }
      expect(await undo, isA<ProgressWriteDropped>());
      await rig.when(() => rig.manual.projectionCurrent);

      final fence = rig.manual.writeFence();
      final releaseEdit = await _holdProgressQueue(rig);
      final newWipe = rig.newWipe();
      final edit = rig.manual.setLightkeeperAccess(false, fence: fence);
      try {
        expect(rig.manual.pending(playerLightkeeperAccessTarget), isTrue);
      } finally {
        releaseEdit();
      }
      await newWipe;
      expect(await edit, isA<ProgressWriteDropped>());
      await rig.when(() => rig.manual.projectionCurrent);
      expect(await _history(rig, rig.manual.scope!), isEmpty);
      expect(
        (await _history(rig, scope)).single.value,
        const ProgressBoolean(true),
      );
      expect(rig.log.wipes[GameMode.pve], isNull);
    },
  );
}
