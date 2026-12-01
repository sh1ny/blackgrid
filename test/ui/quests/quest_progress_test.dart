import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:targrid/domain/catalog.dart';
import 'package:targrid/domain/local_progress.dart';
import 'package:targrid/domain/local_progress_store.dart';
import 'package:targrid_progress/targrid_progress.dart';

import '../../support/m1_widget_harness.dart';
import '../../support/pump_async.dart';
import '../../support/quest_corrections_fixture.dart';
import '../../support/quest_shell_fixture.dart';
import '../../support/quest_test_rig.dart';
import 'quest_widget_harness.dart';

final _fence = CatalogTraderLevels(
  id: 'fence',
  name: 'Fence',
  levels: [0, 1, 2],
  levelRequirements: const {
    1: (playerLevel: 15, standing: 0.2, commerce: 1200),
    2: (playerLevel: 20, standing: 0.0, commerce: 0),
  },
);
const _loyalty = ProgressTarget(
  kind: ProgressEntityKind.trader,
  id: 'fence',
  field: ProgressField.loyalty,
);
final _pane = find.byKey(const ValueKey('quest-progress'));
final _accessBox = find.widgetWithText(
  CheckboxListTile,
  'I have Lightkeeper access',
);
final _search = find.widgetWithText(TextField, 'Find quest or reward item');
final _viewport = find.byKey(const ValueKey('quest-viewport'));

Finder _inProgress(String text) =>
    find.descendant(of: _pane, matching: find.text(text));

Future<void> _progress(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('quest-view-progress')));
  await tester.pumpAndSettle();
  expect(_pane, findsOneWidget);
}

Future<void> _tree(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('quest-view-tree')));
  await tester.pumpAndSettle();
}

QuestTestRig _rig({QuestWidgetDatabase? database}) {
  final rig = QuestTestRig(database: database);
  addTearDown(rig.close);
  return rig;
}

CatalogSnapshot _snapshot({bool cycle = false}) => questSnapshot(
  traders: [_fence],
  tasks: [
    quest(
      'a',
      trader: 'fence',
      kappa: true,
      prerequisites: cycle ? [needs('b')] : [],
    ),
    quest(
      'b',
      trader: 'fence',
      lightkeeper: true,
      prerequisites: cycle ? [needs('a')] : [],
    ),
  ],
);

// Frozen all-false Lightkeeper flags reproduce the missing Seasonal root.
CatalogSnapshot _seasonalSnapshot() => questSnapshot(
  mode: GameMode.seasonal,
  traders: [
    _fence,
    CatalogTraderLevels(id: 'lightkeeper', name: 'Lightkeeper', levels: [1]),
  ],
  tasks: [
    for (final id in ['logged', 'manual', 'failed', 'absent'])
      quest(id, trader: 'fence', kappa: true, lightkeeper: false),
  ],
);

Future<void> _tapAccess(
  WidgetTester tester,
  QuestTestRig rig,
  Finder action,
) async {
  await tester.ensureVisible(action);
  await tester.tap(action);
  await pumpUntilComplete(tester, () => rig.log.settled);
  await tester.pumpAndSettle();
}

Future<void> _recordLoyalty(QuestTestRig rig, int level) async {
  await rig.manual.setLoyalty('fence', level);
  await rig.log.settled;
  expect(rig.manual.failure(_loyalty), isNull);
  expect(rig.manual.disabledReason, isNull);
  await rig
      .when(() => rig.manual.value(_loyalty) == ProgressInteger(level))
      .timeout(const Duration(seconds: 15));
}

ScrollPosition _horizontal(WidgetTester tester) => tester
    .stateList<ScrollableState>(
      find.descendant(of: _viewport, matching: find.byType(Scrollable)),
    )
    .singleWhere((state) => state.position.axis == Axis.horizontal)
    .position;

void main() {
  testWidgets(
    'Seasonal goals explain missing requirements and count only Kappa finishes',
    (tester) async {
      final rig = _rig();
      await tester.runAsync(() async {
        await rig.start(_seasonalSnapshot(), attach: true);
        await mark(rig, 'manual', ProgressTaskStatus.finished);
        rig.logState('logged', ProgressTaskStatus.finished, rig.now, 1);
        rig.logState('failed', ProgressTaskStatus.failed, rig.now, 2);
        await rig.when(
          () =>
              rig.quests.recordedState('logged') ==
                  ProgressTaskStatus.finished &&
              rig.quests.recordedState('failed') == ProgressTaskStatus.failed,
        );
      });
      rig.quests.chooseQuest('absent');
      await pumpQuests(tester, rig.quests, inspector: true);
      expect(find.text('Lightkeeper: not checked'), findsOneWidget);
      expect(find.text('Lightkeeper: not required'), findsNothing);
      await _progress(tester);
      expect(
        _inProgress('Requirements unavailable for this mode'),
        findsOneWidget,
      );
      expect(_inProgress('0 of 0 required quests finished'), findsNothing);
      expect(_inProgress('0 unchecked'), findsOneWidget);
      expect(_inProgress('2 of 4 listed quests finished'), findsOneWidget);
      expect(
        _inProgress(
          "This count excludes trader loyalty, player level and Collector's item hand-ins.",
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('quest-progress-trader-lightkeeper')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Lightkeeper access can be checked, unchecked and undone without changing quests',
    (tester) async {
      late final QuestTestRig rig;
      final store = QuestWidgetDatabase(
        progressClock: () =>
            rig.now = rig.now.add(const Duration(milliseconds: 1)),
      );
      rig = QuestTestRig(database: store);
      addPumpedTearDown(tester, rig.close);
      await tester.runAsync(() async {
        await rig.start(_seasonalSnapshot(), attach: true);
        await mark(rig, 'manual', ProgressTaskStatus.finished);
      });
      await pumpQuests(tester, rig.quests);
      await _progress(tester);
      final undo = _inProgress('Undo access change');
      final redo = _inProgress('Redo access change');
      final manual = _inProgress('Set by you. Targrid does not verify access.');
      final notSet = _inProgress('Not set by you.');

      expect(tester.widget<CheckboxListTile>(_accessBox).value, isFalse);
      expect(notSet, findsOneWidget);
      await _tapAccess(tester, rig, _accessBox);
      expect(tester.widget<CheckboxListTile>(_accessBox).value, isTrue);
      expect(manual, findsOneWidget);
      expect(_inProgress('Clear'), findsNothing);
      await _tapAccess(tester, rig, undo);
      expect(tester.widget<CheckboxListTile>(_accessBox).value, isFalse);
      expect(notSet, findsOneWidget);
      expect(manual, findsNothing);
      await _tapAccess(tester, rig, redo);
      expect(tester.widget<CheckboxListTile>(_accessBox).value, isTrue);
      await _tapAccess(tester, rig, _accessBox);
      expect(tester.widget<CheckboxListTile>(_accessBox).value, isFalse);
      expect(manual, findsOneWidget);
      expect(notSet, findsNothing);
      await _tapAccess(tester, rig, undo);
      expect(tester.widget<CheckboxListTile>(_accessBox).value, isTrue);
      expect(_inProgress('1 of 4 listed quests finished'), findsOneWidget);
      expect(rig.quests.recordedState('manual'), ProgressTaskStatus.finished);
      expect(rig.quests.recordedState('absent'), isNull);
      expect(
        find.byKey(const ValueKey('quest-progress-trader-lightkeeper')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Lightkeeper access waits for committed readback before another action',
    (tester) async {
      final store = QuestWidgetDatabase();
      final rig = QuestTestRig(database: store);
      addPumpedTearDown(tester, rig.close);
      await tester.runAsync(() async {
        await rig.start(_seasonalSnapshot(), attach: true);
        await mark(rig, 'manual', ProgressTaskStatus.finished);
      });
      await pumpQuests(tester, rig.quests);
      await _progress(tester);
      await _tapAccess(tester, rig, _accessBox);

      final read = QuestIoGate();
      addTearDown(read.release);
      store.nextRead = read;
      final undo = find.widgetWithText(OutlinedButton, 'Undo access change');
      final pressUndo = tester.widget<OutlinedButton>(undo).onPressed!;
      await tester.runAsync(() async {
        pressUndo();
        await read.entered;
      });
      await tester.pump();

      expect(tester.widget<CheckboxListTile>(_accessBox).value, isTrue);
      expect(tester.widget<CheckboxListTile>(_accessBox).onChanged, isNull);
      expect(tester.widget<OutlinedButton>(undo).onPressed, isNull);
      read.release();
      await pumpUntilComplete(tester, () => rig.log.settled);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(_accessBox).value, isFalse);
      expect(tester.widget<CheckboxListTile>(_accessBox).onChanged, isNotNull);
    },
  );

  testWidgets(
    'Lightkeeper access reports write and undo failures without changing value',
    (tester) async {
      final store = QuestWidgetDatabase();
      final rig = QuestTestRig(database: store);
      addPumpedTearDown(tester, rig.close);
      await tester.runAsync(() async {
        await rig.start(_seasonalSnapshot(), attach: true);
        await mark(rig, 'manual', ProgressTaskStatus.finished);
      });
      await pumpQuests(tester, rig.quests);
      await _progress(tester);
      await _tapAccess(tester, rig, _accessBox);

      store.appendFailure = const ProgressBusy();
      await _tapAccess(tester, rig, _accessBox);
      expect(_inProgress('Not saved: Local progress is busy.'), findsOneWidget);
      expect(tester.widget<CheckboxListTile>(_accessBox).value, isTrue);
      store.undoFailure = const ProgressStorageFailure('Disk is full.');
      await _tapAccess(tester, rig, _inProgress('Undo access change'));
      expect(_inProgress('Not saved: Disk is full.'), findsOneWidget);
      expect(tester.widget<CheckboxListTile>(_accessBox).value, isTrue);
      final history = await tester.runAsync(
        () => rig.log.enqueueProgress(
          () => store.readProgressHistory(rig.manual.scope!),
        ),
      );
      expect(
        (history! as ProgressSuccess<ProgressHistoryPage>).value.events,
        hasLength(2),
      );
    },
  );

  testWidgets(
    'Progress shows goals and loyalty and preserves the Tree selection and scroll',
    (tester) async {
      final rig = _rig();
      await tester.runAsync(() async {
        await rig.start(
          questSnapshot(
            traders: [_fence],
            items: [marker],
            tasks: [
              for (var i = 0; i < 8; i++)
                quest(
                  'q$i',
                  trader: 'fence',
                  kappa: true,
                  lightkeeper: i == 0 ? true : null,
                  finish: i == 0
                      ? [const CatalogItemReward(itemId: 'marker', quantity: 1)]
                      : [],
                  prerequisites: i == 0 ? [] : [needs('q${i - 1}')],
                ),
            ],
          ),
          attach: true,
        );
        await mark(rig, 'q0', ProgressTaskStatus.finished);
        await _recordLoyalty(rig, 0);
      });
      rig.quests.chooseReward('marker');
      rig.quests.selectQuest('q0');
      await pumpQuests(tester, rig.quests);
      await tester.pumpAndSettle();
      expect(_viewport, findsOneWidget);
      await tester.drag(_viewport, const Offset(-300, 0));
      await tester.pumpAndSettle();
      final offset = _horizontal(tester).pixels;
      expect(offset, greaterThan(0));

      await _progress(tester);
      expect(_viewport, findsNothing);
      expect(_search, findsNothing);
      expect(
        tester
            .widget<Focus>(
              find.byKey(
                const ValueKey('quest-graph-focus'),
                skipOffstage: false,
              ),
            )
            .focusNode!
            .canRequestFocus,
        isFalse,
      );
      expect(_inProgress('Kappa'), findsOneWidget);
      expect(_inProgress('Lightkeeper'), findsOneWidget);
      expect(_inProgress('1 of 8 listed quests finished'), findsOneWidget);
      expect(_inProgress('1 of 1 required quests finished'), findsOneWidget);
      expect(_inProgress('7 unchecked'), findsOneWidget);
      expect(_inProgress('Current loyalty: 0'), findsOneWidget);

      await _tree(tester);
      expect(rig.quests.selectedId, 'q0');
      expect(rig.quests.rewardItemId, 'marker');
      expect(_horizontal(tester).pixels, offset);
    },
  );

  testWidgets(
    'lists next player level and standing, never spending or a standing input',
    (tester) async {
      final rig = _rig();
      await tester.runAsync(() => rig.start(_snapshot(), attach: true));
      await pumpQuests(tester, rig.quests);
      await tester.runAsync(() => _recordLoyalty(rig, 0));
      await _progress(tester);
      expect(_inProgress('Next loyalty: 1'), findsOneWidget);
      expect(_inProgress('Player level: 15'), findsOneWidget);
      expect(_inProgress('Standing: 0.20 · Unchecked'), findsOneWidget);
      expect(
        find.descendant(of: _pane, matching: find.byType(TextField)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: _pane,
          matching: find.textContaining(
            RegExp('commerce|spent|1200|met', caseSensitive: false),
          ),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('unknown current and highest level do not show a target', (
    tester,
  ) async {
    final rig = _rig();
    await tester.runAsync(() => rig.start(_snapshot(), attach: true));
    await pumpQuests(tester, rig.quests);
    await _progress(tester);
    expect(_inProgress('Current loyalty: Unknown'), findsOneWidget);
    expect(_inProgress('Next loyalty: 1'), findsNothing);
    expect(_inProgress('No next loyalty level'), findsNothing);

    await tester.runAsync(() => _recordLoyalty(rig, 2));
    await tester.pumpAndSettle();
    expect(_inProgress('Current loyalty: 2'), findsOneWidget);
    expect(_inProgress('No next loyalty level'), findsOneWidget);
    expect(
      find.descendant(of: _pane, matching: find.textContaining('Standing:')),
      findsNothing,
    );
  });

  testWidgets('Progress does not show facts from an earlier mode or wipe', (
    tester,
  ) async {
    final store = QuestWidgetDatabase();
    final rig = _rig(database: store);
    await tester.runAsync(() async {
      await rig.start(_snapshot(), attach: true);
      await mark(rig, 'a', ProgressTaskStatus.finished);
      await _recordLoyalty(rig, 0);
    });
    await pumpQuests(tester, rig.quests);
    await _progress(tester);
    expect(_inProgress('Current loyalty: 0'), findsOneWidget);
    expect(_inProgress('1 of 1 listed quests finished'), findsOneWidget);
    await _tapAccess(tester, rig, _accessBox);
    expect(tester.widget<CheckboxListTile>(_accessBox).value, isTrue);

    late QuestIoGate read;
    late Future<void> switching;
    await tester.runAsync(() async {
      read = QuestIoGate();
      store.nextRead = read;
      switching = rig.newWipe();
      await read.entered.timeout(const Duration(seconds: 15));
    });
    addTearDown(read.release);
    await tester.pump();
    expect(_inProgress('Current loyalty: 0'), findsNothing);
    expect(_inProgress('Current loyalty: Unknown'), findsOneWidget);
    expect(_inProgress('1 of 1 listed quests finished'), findsNothing);
    expect(tester.widget<CheckboxListTile>(_accessBox).value, isFalse);
    expect(tester.widget<CheckboxListTile>(_accessBox).onChanged, isNull);
    await tester.runAsync(() async {
      read.release();
      await switching;
      await rig.log.settled;
    });

    await tester.runAsync(() => rig.use(GameMode.pve));
    await tester.pumpAndSettle();
    expect(find.text('No quest data for PvE yet'), findsOneWidget);
    expect(find.text('Fence'), findsNothing);
    expect(find.text('Kappa'), findsNothing);
  });

  testWidgets('Progress counts corrected flags and a handed-off finish once', (
    tester,
  ) async {
    const local = 'local-quest:fixture-buttons';
    const official = 'official-buttons';
    const title = 'FIXTURE ONLY: Count buttons';
    final rig = QuestTestRig(
      loadQuestCorrections: () async => questCorrectionsFixture(
        corrections: [
          {
            'mode': 'pvp',
            'key': local,
            'gameVersion': '0.0.0-fixture',
            'observedOn': '2000-01-01',
            'kind': 'missing',
            'title': title,
            'traderId': 'fence',
            'facts': {'kappaRequired': true, 'lightkeeperRequired': false},
          },
          {
            'mode': 'pvp',
            'key': 'local-quest:fixture-patch',
            'gameVersion': '0.0.0-fixture',
            'observedOn': '2000-01-01',
            'kind': 'patch',
            'catalogId': 'patched',
            'facts': {'lightkeeperRequired': true},
          },
        ],
      ),
    );
    addTearDown(rig.close);
    CatalogSnapshot source({required bool caughtUp}) => CatalogSnapshot(
      mode: GameMode.pvp,
      revision: 'quest-corrections-fixture',
      observedAt: rig.now,
      items: const {},
      traders: const {'fence': CatalogTrader(id: 'fence', name: 'Fence')},
      requirements: const [],
      progressCatalog: ProgressCatalog(
        traders: [_fence],
        stations: const [],
        tasks: [
          quest('patched', trader: 'fence', kappa: false, lightkeeper: false),
          if (caughtUp)
            quest(
              official,
              trader: 'fence',
              name: title,
              kappa: true,
              lightkeeper: false,
            ),
        ],
      ),
    );

    void expectGoalCounts() {
      for (final (name, count) in [
        ('Kappa', '1 of 1 listed quests finished'),
        ('Lightkeeper', '0 of 1 required quests finished'),
      ]) {
        final goalRow = find.ancestor(
          of: _inProgress(name),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Column &&
                widget.children.any(
                  (child) => child is Text && child.data == name,
                ),
          ),
        );
        expect(
          find.descendant(of: goalRow, matching: find.text(count)),
          findsOneWidget,
        );
      }
    }

    await tester.runAsync(() async {
      await rig.start(source(caughtUp: false), attach: true);
      expect(rig.manual.progressCatalog?.tasksById, contains(local));
      await mark(
        rig,
        local,
        ProgressTaskStatus.finished,
      ).timeout(const Duration(seconds: 30));
    });
    rig.quests.chooseQuest('patched');
    await pumpQuests(tester, rig.quests, inspector: true);
    expect(find.text('Lightkeeper: required'), findsOneWidget);
    rig.quests.chooseQuest(local);
    await tester.pump();
    expect(find.text('Lightkeeper: not required'), findsOneWidget);
    await _progress(tester);
    expectGoalCounts();

    await tester.runAsync(() async {
      await rig.refresh(source(caughtUp: true));
      await rig
          .when(
            () =>
                rig.quests.recordedState(official) ==
                ProgressTaskStatus.finished,
          )
          .timeout(const Duration(seconds: 30));
    });
    await tester.pumpAndSettle();
    expectGoalCounts();
  });

  testWidgets('invalid Tree does not hide Progress', (tester) async {
    final rig = _rig();
    await tester.runAsync(() async {
      await rig.start(_snapshot(cycle: true), attach: true);
      await _recordLoyalty(rig, 0);
    });
    await pumpQuests(tester, rig.quests);
    expect(
      find.text("Quest prerequisites in this data can't be drawn"),
      findsOneWidget,
    );
    await _progress(tester);
    expect(_inProgress('0 of 1 listed quests finished'), findsOneWidget);
    expect(_inProgress('0 of 1 required quests finished'), findsOneWidget);
    expect(_inProgress('Current loyalty: 0'), findsOneWidget);
  });

  for (final cycle in [false, true]) {
    testWidgets(
      'read failure leaves catalog counts and names the failure ($cycle)',
      (tester) async {
        final store = QuestWidgetDatabase();
        final rig = _rig(database: store);
        await tester.runAsync(() async {
          await rig.start(_snapshot(cycle: cycle));
          await rig.newWipe();
          store.readFailure = const ProgressStorageFailure(
            'Progress file locked.',
          );
          rig.manual.attach();
          await rig.log.settled;
          expect(rig.manual.progressUnavailableReason, isNotNull);
        });
        await pumpQuests(tester, rig.quests);
        await _progress(tester);
        expect(
          _inProgress('Finished quests unknown · 1 required quests'),
          findsOneWidget,
        );
        expect(
          _inProgress('Finished quests unknown · 1 listed quests'),
          findsOneWidget,
        );
        expect(tester.widget<CheckboxListTile>(_accessBox).onChanged, isNull);
        expect(_inProgress('1 unchecked'), findsNWidgets(2));
        expect(_inProgress('Current loyalty: Unknown'), findsOneWidget);
        expect(
          _inProgress('Progress could not be read: Progress file locked.'),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets(
    'standing stays unchecked for zero, unknown, and a set Fence cooldown reputation',
    (tester) async {
      final app = await pumpM1(tester);
      await installQuestCatalog(
        tester,
        app,
        questSnapshot(
          traders: [
            _fence,
            CatalogTraderLevels(
              id: 'missing',
              name: 'Missing threshold',
              levels: [1, 2],
            ),
          ],
          tasks: [quest('a', trader: 'fence')],
        ),
      );
      await pumpUntilComplete(tester, () async {
        expect(
          await app.services.settings.setFenceReputation(GameMode.pvp, 6),
          isTrue,
        );
        await app.services.manualProgress.setLoyalty('fence', 1);
        await app.services.manualProgress.setLoyalty('missing', 1);
        await app.services.localProgress.settled;
      });
      await tester.tap(find.byKey(const ValueKey('nav-quests')));
      await tester.pumpAndSettle();
      await _progress(tester);
      expect(_inProgress('Standing: 0.00 · Unchecked'), findsOneWidget);
      expect(_inProgress('Standing: Unknown · Unchecked'), findsOneWidget);
    },
  );

  testWidgets('Ctrl F on Progress returns to Tree and focuses search', (
    tester,
  ) async {
    final app = await pumpM1(tester);
    await installQuestCatalog(tester, app, _snapshot());
    await tester.tap(find.byKey(const ValueKey('nav-quests')));
    await tester.pumpAndSettle();
    await _progress(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    final editable = find.descendant(
      of: _search,
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
    expect(_pane, findsNothing);
  });

  testWidgets('inspector quest link returns to Tree and reveals its quest', (
    tester,
  ) async {
    final app = await pumpM1(tester);
    await installQuestCatalog(
      tester,
      app,
      questSnapshot(
        traders: traders,
        tasks: [
          quest('quality', name: 'Quality Standard'),
          quest(
            'airmail',
            name: 'Airmail',
            trader: 'mechanic',
            prerequisites: [needs('quality')],
          ),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey('nav-quests')));
    app.services.questTree.openQuest('airmail');
    await tester.pumpAndSettle();
    await _progress(tester);
    final link = find.byKey(const ValueKey('quest-inspector-path-quality'));
    expect(link, findsOneWidget);
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(_pane, findsNothing);
    expect(app.services.questTree.currentTrader?.id, 'therapist');
    expect(app.services.questTree.selectedId, 'quality');
    expect(
      tester.getRect(_viewport).contains(tester.getCenter(node('quality'))),
      isTrue,
    );
  });
}
