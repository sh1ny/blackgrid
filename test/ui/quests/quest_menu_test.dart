import 'package:blackgrid/domain/catalog.dart';
import 'package:blackgrid/domain/local_progress.dart';
import 'package:blackgrid/domain/local_progress_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_async.dart';
import '../../support/quest_test_rig.dart';
import 'quest_widget_harness.dart';

final _tasks = [quest('q', name: 'Debut'), quest('other', name: 'Other job')];
const _target = ProgressTarget(
  kind: ProgressEntityKind.task,
  id: 'other',
  field: ProgressField.state,
);
Finder _entry(String text) => find.widgetWithText(MenuItemButton, text);

Future<(QuestTestRig, QuestWidgetDatabase)> _mount(
  WidgetTester tester, {
  GameMode mode = GameMode.pvp,
  bool inspector = false,
}) async {
  final store = QuestWidgetDatabase();
  final h = QuestTestRig(database: store);
  addPumpedTearDown(tester, h.close);
  await tester.runAsync(
    () => h.start(questSnapshot(mode: mode, tasks: _tasks), attach: true),
  );
  await pumpQuests(tester, h.quests, inspector: inspector);
  return (h, store);
}

Future<void> _activate(WidgetTester tester, QuestTestRig h, String text) async {
  await tester.tap(_entry(text));
  await tester.pumpAndSettle();
  expect(_entry(text), findsNothing, reason: '$text should close the menu');
  await pumpUntilComplete(tester, () => h.log.settled);
  await tester.pumpAndSettle();
}

Future<void> _showFromKey(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  await clickNode(tester, node('q'));
  await tester.pumpAndSettle();
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pumpAndSettle();
}

FocusNode _graphFocus(WidgetTester tester) => tester
    .widget<Focus>(find.byKey(const ValueKey('quest-graph-focus')))
    .focusNode!;

void main() {
  testWidgets('quest-tree: Marking a quest finished', (tester) async {
    final (h, store) = await _mount(tester);
    await rightClick(tester, node('q'));
    expect(
      tester
          .widget<MenuItemButton>(_entry('Mark started'))
          .focusNode
          ?.hasPrimaryFocus,
      isTrue,
    );
    final gate = QuestIoGate();
    addTearDown(gate.release);
    store.nextAppend = gate;
    final press = tester
        .widget<MenuItemButton>(_entry('Mark finished'))
        .onPressed!;
    await tester.runAsync(() async {
      press();
      await gate.entered;
    });
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: node('q'), matching: find.text('Saving…')),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      gate.release();
      await h.when(
        () => h.quests.recordedState('q') == ProgressTaskStatus.finished,
      );
    });
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: node('q'), matching: glyph('Finished')),
      findsOneWidget,
    );
    await rightClick(tester, node('q'));
    expect(find.text('Finished · Set by hand'), findsOneWidget);
  });

  testWidgets('quest-tree: Clear and undo', (tester) async {
    final (h, _) = await _mount(tester);
    await tester.runAsync(() => mark(h, 'q', ProgressTaskStatus.finished));
    await rightClick(tester, node('q'));
    await _activate(tester, h, 'Clear state');
    expect(
      find.descendant(of: node('q'), matching: glyph('Unknown')),
      findsOneWidget,
    );
    await rightClick(tester, node('q'));
    await _activate(tester, h, 'Undo last change');
    expect(
      find.descendant(of: node('q'), matching: glyph('Finished')),
      findsOneWidget,
    );
    await rightClick(tester, node('q'));
    expect(_entry('Redo last change'), findsOneWidget);
  });

  testWidgets('quest-tree: Mark or Clear fails', (tester) async {
    final (h, store) = await _mount(tester, inspector: true);
    await tester.runAsync(() => mark(h, 'q', ProgressTaskStatus.finished));
    store.appendFailure = const ProgressStorageFailure('disk full');
    await rightClick(tester, node('q'));
    await _activate(tester, h, 'Clear state');
    expect(find.text("Couldn't save Debut: disk full"), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).duration,
      const Duration(seconds: 8),
    );
    expect(
      find.descendant(of: node('q'), matching: find.text('Not saved')),
      findsOneWidget,
    );
    final inspectorState = find.byKey(const ValueKey('quest-inspector-state'));
    expect(
      find.descendant(
        of: inspectorState,
        matching: find.textContaining('Not saved'),
      ),
      findsOneWidget,
    );
    expect(h.quests.recordedState('q'), ProgressTaskStatus.finished);
    await tester.runAsync(() async {
      h.logState('other', ProgressTaskStatus.started, h.now, 1);
      await h.when(
        () => h.quests.recordedState('other') == ProgressTaskStatus.started,
      );
    });
    await tester.pump();
    expect(
      find.descendant(of: node('q'), matching: find.text('Not saved')),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    await pumpUntilComplete(tester, () => h.log.settled);
    await tester.pumpAndSettle();
    expect(find.text('Not saved'), findsNothing);
    expect(h.quests.recordedState('q'), isNull);
  });

  testWidgets('quest-tree: Undo conflict', (tester) async {
    final (h, store) = await _mount(tester);
    await tester.runAsync(() => mark(h, 'q', ProgressTaskStatus.finished));
    store.undoFailure = const ProgressUndoConflict('winner changed');
    await rightClick(tester, node('q'));
    await _activate(tester, h, 'Undo last change');
    expect(
      find.text(
        "Couldn't undo Debut: This value changed; it now shows the latest.",
      ),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Not saved'), findsNothing);
    await rightClick(tester, node('q'));
    expect(_entry('Undo last change'), findsOneWidget);
  });

  testWidgets('quest-tree: Undo storage failure', (tester) async {
    final (h, store) = await _mount(tester);
    await tester.runAsync(() => mark(h, 'q', ProgressTaskStatus.finished));
    store.undoFailure = const ProgressStorageFailure('disk full');
    await rightClick(tester, node('q'));
    await _activate(tester, h, 'Undo last change');
    expect(find.text("Couldn't undo Debut: disk full"), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(h.quests.recordedState('q'), ProgressTaskStatus.finished);
    await rightClick(tester, node('q'));
    expect(
      tester.widget<MenuItemButton>(_entry('Undo last change')).onPressed,
      isNotNull,
    );
  });

  testWidgets('quest-tree: First save creates the wipe, then fails', (
    tester,
  ) async {
    final (h, store) = await _mount(tester, mode: GameMode.pve);
    expect(h.manual.activeCycleId, isNull);
    final gate = QuestIoGate();
    addTearDown(gate.release);
    store.nextRead = gate;
    store.appendFailure = const ProgressBusy();
    await rightClick(tester, node('q'));
    final press = tester
        .widget<MenuItemButton>(_entry('Mark started'))
        .onPressed!;
    await tester.runAsync(() async {
      press();
      await gate.entered;
      await h.when(() => h.quests.saveFailure('q') != null);
    });
    await tester.pumpAndSettle();
    expect(
      find.text("Couldn't save Debut: Local progress is busy."),
      findsOneWidget,
    );
    final newCycle = h.manual.activeCycleId;
    expect(newCycle, isNotNull);
    expect(h.quests.projectionCurrent, isFalse);
    final retry = tester
        .widget<SnackBarAction>(find.byType(SnackBarAction))
        .onPressed;
    await tester.runAsync(() async {
      retry();
      expect(h.quests.saving('q'), isTrue);
      gate.release();
      await h.when(
        () => h.quests.recordedState('q') == ProgressTaskStatus.started,
      );
    });
    await tester.pumpAndSettle();
    expect(h.manual.scope?.cycleId, newCycle);
    expect(find.text('Not saved'), findsNothing);
  });

  for (final change in ['mode', 'wipe', 'catalog', 'trader']) {
    testWidgets('quest-tree: Scope changes while the menu is open ($change)', (
      tester,
    ) async {
      final (h, _) = await _mount(tester);
      if (change == 'trader') {
        await tester.runAsync(
          () => h.refresh(
            questSnapshot(
              traders: traders,
              tasks: [
                _tasks.first,
                quest('trade', trader: 'mechanic'),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
      }
      await rightClick(tester, node('q'));
      expect(_entry('Mark started'), findsOneWidget);
      await tester.runAsync(() async {
        switch (change) {
          case 'mode':
            await h.start(questSnapshot(mode: GameMode.pve, tasks: _tasks));
          case 'wipe':
            await h.newWipe();
          case 'catalog':
            await h.refresh(questSnapshot(tasks: _tasks));
          case 'trader':
            h.quests.switchTrader('mechanic');
        }
      });
      await tester.pumpAndSettle();
      expect(_entry('Mark started'), findsNothing);
      expect(h.quests.recordedState('q'), isNull);
    });
  }

  testWidgets('quest-tree: Stale pick after a mode change', (tester) async {
    final (h, store) = await _mount(tester);
    await tester.runAsync(h.newWipe);
    await tester.runAsync(() => h.when(() => h.quests.projectionCurrent));
    await rightClick(tester, node('q'));
    final press = tester
        .widget<MenuItemButton>(_entry('Mark finished'))
        .onPressed!;
    final gate = QuestIoGate();
    addTearDown(gate.release);
    store.nextAppend = gate;
    await tester.runAsync(() async {
      final blocker = h.log.appendManual(
        GameMode.pvp,
        _target,
        const ProgressTaskState(ProgressTaskStatus.started),
      );
      await gate.entered;
      press();
      expect(h.quests.saving('q'), isTrue);
      h.catalogInputs.snapshots[GameMode.pve] = questSnapshot(
        mode: GameMode.pve,
        tasks: _tasks,
      );
      await h.use(GameMode.pve);
      await h.use(GameMode.pvp);
      gate.release();
      await blocker;
      await h.log.settled;
      await h.when(() => h.quests.projectionCurrent);
    });
    await tester.pumpAndSettle();
    expect(h.quests.recordedState('q'), isNull);
    expect(find.text('Not saved'), findsNothing);
  });

  testWidgets('quest-tree: Undo acts on the change the player saw', (
    tester,
  ) async {
    final (h, _) = await _mount(tester);
    await tester.runAsync(() => mark(h, 'q', ProgressTaskStatus.finished));
    await rightClick(tester, node('q'));
    final press = tester
        .widget<MenuItemButton>(_entry('Undo last change'))
        .onPressed!;
    await tester.runAsync(() async {
      h.logState(
        'q',
        ProgressTaskStatus.failed,
        h.now.add(const Duration(minutes: 3)),
        1,
      );
      await h.when(
        () => h.quests.recordedState('q') == ProgressTaskStatus.failed,
      );
    });
    await tester.pumpAndSettle();
    expect(find.text('Failed · From game logs'), findsOneWidget);
    expect(
      find.descendant(
        of: _entry('Mark failed'),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
    expect(_entry('Undo last change'), findsNothing);
    await tester.runAsync(() async {
      press();
      await h.log.settled;
    });
    await tester.pumpAndSettle();
    expect(h.quests.recordedState('q'), ProgressTaskStatus.failed);
    expect(find.textContaining("Couldn't undo"), findsNothing);
    await rightClick(tester, node('q'));
    expect(_entry('Undo last change'), findsNothing);
    expect(find.text('Failed · From game logs'), findsOneWidget);
  });

  testWidgets('a log update enables Clear while the Unknown menu stays open', (
    tester,
  ) async {
    final (h, _) = await _mount(tester);
    await tester.runAsync(h.newWipe);
    await tester.runAsync(() => h.when(() => h.quests.projectionCurrent));
    await rightClick(tester, node('q'));
    expect(
      tester.widget<MenuItemButton>(_entry('Clear state')).onPressed,
      isNull,
    );
    await tester.runAsync(() async {
      h.logState('q', ProgressTaskStatus.started, h.now, 1);
      await h.when(
        () => h.quests.recordedState('q') == ProgressTaskStatus.started,
      );
    });
    await tester.pumpAndSettle();
    expect(find.text('Started · From game logs'), findsOneWidget);
    expect(
      tester.widget<MenuItemButton>(_entry('Clear state')).onPressed,
      isNotNull,
    );
    await _activate(tester, h, 'Clear state');
    expect(
      find.descendant(of: node('q'), matching: glyph('Unknown')),
      findsOneWidget,
    );
  });

  testWidgets('quest-tree: Stale pick after a wipe change', (tester) async {
    final (h, store) = await _mount(tester, inspector: true);
    await tester.runAsync(() async {
      await mark(h, 'q', ProgressTaskStatus.started);
      await h.log.settled;
    });
    await rightClick(tester, node('q'));
    final press = tester
        .widget<MenuItemButton>(_entry('Mark finished'))
        .onPressed!;
    final gate = QuestIoGate();
    addTearDown(gate.release);
    store.nextRead = gate;
    await tester.runAsync(() async {
      final old = h.manual.activeCycleId;
      final switched = h.newWipe();
      await gate.entered;
      expect(h.manual.activeCycleId, isNot(old));
      expect(h.quests.projectionCurrent, isFalse);
      press();
      expect(h.quests.saving('q'), isFalse);
      gate.release();
      await switched;
    });
    await pumpUntilComplete(tester, () => h.log.settled);
    await tester.pumpAndSettle();
    expect(_entry('Mark finished'), findsNothing);
    expect(find.text('Not saved'), findsNothing);
    expect(find.text('Retry'), findsNothing);
    expect(h.quests.recordedState('q'), isNull);
  });

  testWidgets('quest-tree: Entries disabled', (tester) async {
    final (h, store) = await _mount(tester);
    await tester.runAsync(() async {
      await mark(h, 'q', ProgressTaskStatus.finished);
      store.readFailure = const ProgressStorageFailure('Progress file locked.');
      h.logState('other', ProgressTaskStatus.started, h.now, 1);
      await h.when(() => h.manual.progressUnavailableReason != null);
    });
    await tester.pumpAndSettle();
    await rightClick(tester, node('q'));
    for (final text in [
      'Mark started',
      'Mark finished',
      'Mark failed',
      'Clear state',
    ]) {
      expect(tester.widget<MenuItemButton>(_entry(text)).onPressed, isNull);
    }
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('quest-menu-footnote')),
        matching: find.textContaining('Progress file locked.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('quest-tree: Escape returns focus', (tester) async {
    final (h, _) = await _mount(tester);
    await _showFromKey(tester, LogicalKeyboardKey.contextMenu);
    expect(
      tester
          .widget<MenuItemButton>(_entry('Mark started'))
          .focusNode
          ?.hasPrimaryFocus,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_entry('Mark started'), findsNothing);
    expect(_graphFocus(tester).hasPrimaryFocus, isTrue);
    expect(h.quests.focusedId, 'q');
    expect(h.quests.selectedId, 'q');
  });

  testWidgets('quest-tree: Picking by keyboard', (tester) async {
    final (h, _) = await _mount(tester);
    await _showFromKey(tester, LogicalKeyboardKey.f10, shift: true);
    expect(
      tester
          .widget<MenuItemButton>(_entry('Mark started'))
          .focusNode
          ?.hasPrimaryFocus,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_entry('Mark started'), findsNothing);
    await pumpUntilComplete(tester, () => h.log.settled);
    await tester.pumpAndSettle();
    expect(_entry('Mark started'), findsNothing);
    expect(h.quests.recordedState('q'), ProgressTaskStatus.finished);
  });
}
