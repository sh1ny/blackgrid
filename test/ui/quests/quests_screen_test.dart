import 'package:blackgrid/domain/catalog.dart';
import 'package:blackgrid/domain/local_progress.dart';
import 'package:blackgrid/domain/local_progress_store.dart';
import 'package:blackgrid/ui/ember/ember_theme.dart';
import 'package:blackgrid/ui/map_quests_section.dart';
import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/quest_test_rig.dart';
import 'quest_widget_harness.dart';

const _reward = CatalogItemReward(itemId: 'marker', quantity: 2);

QuestTestRig _rig({QuestWidgetDatabase? store}) {
  final h = QuestTestRig(database: store);
  addTearDown(h.close);
  return h;
}

CatalogSnapshot _graph({bool chain = true}) => questSnapshot(
  traders: traders,
  items: [marker],
  tasks: [
    quest('quality', name: 'Quality Standard'),
    quest('hidden', name: 'A hidden job', trader: 'unlisted'),
    quest(
      'airmail',
      name: 'Airmail',
      trader: 'mechanic',
      prerequisites: [needs('quality'), needs('hidden')],
    ),
    quest(
      'signal',
      name: 'Signal',
      trader: 'mechanic',
      prerequisites: chain ? [needs('airmail')] : const [],
    ),
    quest('supply', name: 'Supplies', trader: 'mechanic', finish: [_reward]),
  ],
);

Future<void> _start(
  WidgetTester tester,
  QuestTestRig h,
  CatalogSnapshot snapshot,
) async {
  await tester.runAsync(() => h.start(snapshot, attach: true));
}

void main() {
  testWidgets('quest-tree: Switching trader keeps the area', (tester) async {
    final h = _rig();
    await _start(tester, h, _graph());
    await pumpQuests(tester, h.quests);
    expect(node('quality'), findsOneWidget);
    expect(node('airmail'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('quest-trader-mechanic')));
    await tester.pumpAndSettle();
    expect(find.text('Mechanic'), findsAtLeastNWidgets(2));
    expect(node('airmail'), findsOneWidget);
    expect(
      find.text('3 quests · 2 in chains · 1 standalone · 2 from other traders'),
      findsOneWidget,
    );
    expect(find.text('Find quest or reward item'), findsOneWidget);
  });

  testWidgets('quest-tree: Cross-trader prerequisite', (tester) async {
    final h = _rig();
    await _start(tester, h, _graph());
    h.quests.switchTrader('mechanic');
    await pumpQuests(tester, h.quests);
    expect(
      find.descendant(of: node('quality'), matching: find.text('Therapist')),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(node('quality')).dx,
      lessThan(tester.getTopLeft(node('airmail')).dx),
    );
  });

  testWidgets('quest-tree: Opening the owning trader', (tester) async {
    final h = _rig();
    await _start(tester, h, _graph());
    h.quests.switchTrader('mechanic');
    await pumpQuests(tester, h.quests, inspector: true);
    await clickNode(tester, node('quality'));
    await tester.pump();
    await tester.tap(find.text("Open in Therapist's quests"));
    await tester.pumpAndSettle();
    expect(node('airmail'), findsNothing);
    expect(node('quality'), findsOneWidget);
    expect(h.quests.selectedId, 'quality');
    expect(
      find.text('Nothing; this quest has no prerequisite'),
      findsOneWidget,
    );
  });

  testWidgets('quest-tree: Owning trader not in the catalog', (tester) async {
    final h = _rig();
    await _start(tester, h, _graph());
    h.quests.switchTrader('mechanic');
    await pumpQuests(tester, h.quests, inspector: true);
    expect(
      find.descendant(of: node('hidden'), matching: find.text('Other trader')),
      findsOneWidget,
    );
    await clickNode(tester, node('hidden'));
    await tester.pump();
    expect(find.textContaining('Open in '), findsNothing);
  });

  testWidgets('quest-tree: Path highlight', (tester) async {
    final h = _rig();
    await _start(tester, h, _graph());
    h.quests.switchTrader('mechanic');
    await pumpQuests(tester, h.quests);
    await clickNode(tester, node('airmail'));
    await tester.pump();
    expect(_opacity(tester, 'signal'), .32);
    expect(_opacity(tester, 'supply'), .32);
    expect(_opacity(tester, 'quality'), 1);
    expect(
      tester.getSemantics(_nodeSemantics('airmail')),
      matchesSemantics(
        label: 'Airmail, Unknown',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
  });

  testWidgets('quest-tree: Clearing the selection', (tester) async {
    final h = _rig();
    await _start(tester, h, _graph());
    h.quests.switchTrader('mechanic');
    await pumpQuests(tester, h.quests);
    await clickNode(tester, node('airmail'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(_opacity(tester, 'supply'), 1);
    await clickNode(tester, node('airmail'));
    await tester.pump();
    final graph = tester.getRect(find.byKey(const ValueKey('quest-viewport')));
    await tester.tapAt(graph.bottomLeft + const Offset(10, -12));
    await tester.pump();
    expect(_opacity(tester, 'signal'), 1);
  });

  testWidgets('quest-tree: States from the store', (tester) async {
    final h = _rig();
    await _start(
      tester,
      h,
      questSnapshot(
        tasks: [
          for (final id in ['start', 'finish', 'fail', 'empty']) quest(id),
        ],
      ),
    );
    await tester.runAsync(() async {
      await mark(h, 'finish', ProgressTaskStatus.finished);
      h.logState('start', ProgressTaskStatus.started, h.now, 1);
      h.logState('fail', ProgressTaskStatus.failed, h.now, 2);
      await h.when(
        () => h.quests.recordedState('fail') == ProgressTaskStatus.failed,
      );
    });
    await pumpQuests(tester, h.quests);
    for (final (id, word) in [
      ('start', 'Started'),
      ('finish', 'Finished'),
      ('fail', 'Failed'),
      ('empty', 'Unknown'),
    ]) {
      expect(
        find.descendant(of: node(id), matching: glyph(word)),
        findsOneWidget,
      );
    }
  });

  testWidgets('quest-tree: Cleared state', (tester) async {
    final h = _rig();
    await _start(tester, h, questSnapshot(tasks: [quest('q')]));
    await tester.runAsync(() async {
      await mark(h, 'q', ProgressTaskStatus.finished);
      await mark(h, 'q', null);
    });
    await pumpQuests(tester, h.quests);
    expect(
      find.descendant(of: node('q'), matching: glyph('Unknown')),
      findsOneWidget,
    );
  });

  testWidgets('quest-tree: Selection and filter together', (tester) async {
    final h = _rig();
    await _start(tester, h, _graph());
    h.quests.switchTrader('mechanic');
    h.quests.chooseReward('marker');
    await pumpQuests(tester, h.quests);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: node('supply'), matching: find.text('×2')),
      findsOneWidget,
    );
    expect(_opacity(tester, 'airmail'), .32);
    await tester.ensureVisible(node('airmail'));
    await clickNode(tester, node('airmail'));
    await tester.pump();
    expect(
      find.descendant(of: node('supply'), matching: find.text('×2')),
      findsOneWidget,
    );
    expect(_opacity(tester, 'supply'), .32);
    expect(_opacity(tester, 'airmail'), 1);
    await tester.tap(find.byTooltip('Clear reward filter'));
    await tester.pump();
    expect(find.text('×2'), findsNothing);
    expect(_opacity(tester, 'supply'), .32);
    expect(h.quests.selectedId, 'airmail');
  });

  testWidgets('quest-tree: Trader with no match', (tester) async {
    final h = _rig();
    final tasks = [
      quest('tiny', name: 'Only one'),
      for (var i = 0; i < 33; i++)
        quest(
          'm$i',
          trader: 'mechanic',
          prerequisites: [if (i > 0) needs('m${i - 1}')],
          finish: [if (i == 32) _reward],
        ),
    ];
    await _start(
      tester,
      h,
      questSnapshot(traders: traders, items: [marker], tasks: tasks),
    );
    h.quests.switchTrader('mechanic');
    h.quests.chooseReward('marker');
    await pumpQuests(tester, h.quests);
    await tester.pumpAndSettle();
    final right = tester
        .getRect(find.byKey(const ValueKey('quest-viewport')))
        .right;
    expect(tester.getRect(node('m32')).right, lessThanOrEqualTo(right));
    expect(tester.getRect(node('m0')).right, lessThan(0));
    await tester.tap(find.byKey(const ValueKey('quest-trader-therapist')));
    await tester.pumpAndSettle();
    expect(
      find.text('No quests from Therapist reward MS2000 marker'),
      findsOneWidget,
    );
    expect(node('tiny').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(node('tiny')).dx, greaterThan(0));
  });

  testWidgets('quest-tree: Refresh in the same mode', (tester) async {
    final h = _rig();
    await _start(
      tester,
      h,
      questSnapshot(
        traders: traders,
        tasks: [
          quest('a'),
          quest('b', prerequisites: [needs('a')]),
          quest('stock'),
        ],
      ),
    );
    await pumpQuests(tester, h.quests);
    final old = tester.getTopLeft(node('stock')).dy;
    await tester.runAsync(
      () => h.refresh(
        questSnapshot(
          traders: traders,
          tasks: [
            quest('a'),
            quest('b', prerequisites: [needs('a')]),
            quest('c', prerequisites: [needs('a')]),
            quest('stock'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(node('stock')).dy, greaterThan(old));
  });

  testWidgets('quest-tree: Cycle in the data', (tester) async {
    final h = _rig();
    await _start(
      tester,
      h,
      questSnapshot(
        tasks: [
          quest('loop', prerequisites: [needs('loop')]),
        ],
      ),
    );
    await pumpQuests(tester, h.quests);
    expect(
      find.text("Quest prerequisites in this data can't be drawn"),
      findsOneWidget,
    );
    expect(
      find.textContaining('The prerequisite list loops back on itself.'),
      findsOneWidget,
    );
    expect(node('loop'), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        theme: blackgridTheme(Brightness.dark),
        home: QuestsSection(controller: h.manual),
      ),
    );
    expect(find.textContaining('No quest is started.'), findsOneWidget);
  });

  testWidgets('quest-tree: Data fixed by a refresh', (tester) async {
    final h = _rig();
    await _start(
      tester,
      h,
      questSnapshot(
        tasks: [
          quest('loop', prerequisites: [needs('loop')]),
        ],
      ),
    );
    await pumpQuests(tester, h.quests);
    expect(
      find.text("Quest prerequisites in this data can't be drawn"),
      findsOneWidget,
    );
    await tester.runAsync(
      () => h.refresh(questSnapshot(tasks: [quest('loop')])),
    );
    await tester.pumpAndSettle();
    expect(
      find.text("Quest prerequisites in this data can't be drawn"),
      findsNothing,
    );
    expect(node('loop'), findsOneWidget);
  });

  testWidgets('no data routes to Item and map data', (tester) async {
    final h = _rig();
    await _start(tester, h, questSnapshot());
    var opened = false;
    await pumpQuests(tester, h.quests, onOpenItemData: () => opened = true);
    expect(find.text('No quest data for PvP yet'), findsOneWidget);
    await tester.tap(find.text('Open item data in Settings'));
    expect(opened, isTrue);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  testWidgets('quest-tree: Progress file locked', (tester) async {
    final store = QuestWidgetDatabase();
    final h = _rig(store: store);
    await _start(tester, h, questSnapshot(tasks: [quest('locked')]));
    await tester.runAsync(() async {
      await mark(h, 'locked', ProgressTaskStatus.finished);
      store.readFailure = const ProgressStorageFailure('Progress file locked.');
      h.logState('unrelated', ProgressTaskStatus.started, h.now, 1);
      await h.when(() => h.manual.progressUnavailableReason != null);
    });
    await pumpQuests(tester, h.quests);
    expect(find.text("Progress can't be read for PvP"), findsOneWidget);
    expect(
      find.descendant(of: node('locked'), matching: glyph('Unknown')),
      findsOneWidget,
    );
    await rightClick(tester, node('locked'));
    expect(
      tester
          .widget<MenuItemButton>(
            find.widgetWithText(MenuItemButton, 'Mark finished'),
          )
          .onPressed,
      isNull,
    );
  });

  for (final surface in ['selected quest', 'unlock path', 'reward matches']) {
    testWidgets('quest-tree: Read fails after a known state ($surface)', (
      tester,
    ) async {
      final store = QuestWidgetDatabase();
      final h = _rig(store: store);
      await _start(
        tester,
        h,
        questSnapshot(
          items: [marker],
          tasks: [
            quest('first', finish: [_reward]),
            quest('next', prerequisites: [needs('first')]),
          ],
        ),
      );
      await tester.runAsync(
        () => mark(h, 'first', ProgressTaskStatus.finished),
      );
      if (surface == 'reward matches') {
        h.quests.chooseReward('marker');
      } else {
        h.quests.selectQuest(surface == 'selected quest' ? 'first' : 'next');
      }
      await pumpQuests(tester, h.quests, inspector: true);
      final row = find.byKey(
        ValueKey(switch (surface) {
          'selected quest' => 'quest-inspector-state',
          'unlock path' => 'quest-inspector-path-first',
          _ => 'quest-inspector-reward-first',
        }),
      );
      void state(String word) {
        expect(
          find.descendant(
            of: row,
            matching: find.text(
              surface == 'selected quest' && word == 'Finished'
                  ? 'Finished · Set by hand'
                  : word,
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: node('first'), matching: glyph(word)),
          findsOneWidget,
        );
      }

      state('Finished');
      await tester.runAsync(() async {
        store.readFailure = const ProgressStorageFailure(
          'Progress file locked.',
        );
        h.logState('unrelated', ProgressTaskStatus.started, h.now, 1);
        await h.when(() => h.manual.progressUnavailableReason != null);
      });
      await tester.pumpAndSettle();
      state('Unknown');
      expect(find.text("Progress can't be read for PvP"), findsOneWidget);
      await tester.runAsync(() async {
        store.readFailure = null;
        h.logState('unrelated', ProgressTaskStatus.finished, h.now, 2);
        await h.when(() => h.quests.projectionCurrent);
      });
      await tester.pumpAndSettle();
      state('Finished');
      expect(find.text("Progress can't be read for PvP"), findsNothing);
    });
  }

  testWidgets('quest-tree: Screen reader label', (tester) async {
    final semantics = tester.ensureSemantics();
    final h = _rig();
    await _start(tester, h, _graph());
    h.quests.switchTrader('mechanic');
    await pumpQuests(tester, h.quests);
    expect(
      find.bySemanticsLabel('Quality Standard, Therapist, Unknown'),
      findsOneWidget,
    );
    await clickNode(tester, node('quality'));
    await tester.pump();
    expect(
      tester.getSemantics(_nodeSemantics('quality')),
      matchesSemantics(
        label: 'Quality Standard, Therapist, Unknown',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('dense fallback counts external quests only in the grid total', (
    tester,
  ) async {
    final h = _rig();
    await _start(
      tester,
      h,
      questSnapshot(
        traders: traders,
        tasks: [
          for (var i = 0; i < 60; i++) quest('ext$i'),
          for (var i = 0; i < 40; i++)
            quest(
              'local$i',
              trader: 'mechanic',
              prerequisites: [for (var j = 0; j < 60; j++) needs('ext$j')],
            ),
        ],
      ),
    );
    h.quests.switchTrader('mechanic');
    await pumpQuests(tester, h.quests);
    expect(find.text('All quests · 100 (links not drawn)'), findsOneWidget);
    expect(
      find.text('40 quests · 60 from other traders · links not drawn'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Too many links to draw for Mechanic. The unlock path is in the inspector.',
      ),
      findsOneWidget,
    );
    await clickNode(tester, node('local0'));
    await tester.pump();
    expect(h.quests.unlockPath!.taskIds, hasLength(60));
  });
}

double _opacity(WidgetTester tester, String id) => tester
    .widget<Opacity>(
      find.descendant(of: node(id), matching: find.byType(Opacity)).first,
    )
    .opacity;

Finder _nodeSemantics(String id) =>
    find.byKey(ValueKey('quest-node-$id-semantics'));
