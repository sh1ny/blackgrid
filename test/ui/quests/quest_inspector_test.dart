import 'package:blackgrid/domain/local_progress.dart';
import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/quest_test_rig.dart';
import 'quest_widget_harness.dart';

QuestTestRig _rig() {
  final h = QuestTestRig();
  addTearDown(h.close);
  return h;
}

Finder get _inspector => find.byKey(const ValueKey('quest-inspector'));
Finder _inside(String text) =>
    find.descendant(of: _inspector, matching: find.text(text));

void main() {
  testWidgets('quest-tree: Full details', (tester) async {
    final h = _rig();
    await tester.runAsync(() async {
      await h.start(
        questSnapshot(
          traders: traders,
          items: [marker],
          tasks: [
            for (var i = 1; i <= 14; i++)
              quest(
                'gs$i',
                name: 'Gunsmith Part $i',
                trader: 'mechanic',
                prerequisites: [if (i > 1) needs('gs${i - 1}')],
                kappa: i <= 13,
                lightkeeper: false,
                start: [
                  if (i == 13)
                    const CatalogItemReward(itemId: 'marker', quantity: 1),
                ],
                finish: [
                  if (i == 13)
                    const CatalogItemReward(itemId: 'marker', quantity: 3),
                ],
              ),
          ],
        ),
        attach: true,
      );
      await mark(h, 'gs1', ProgressTaskStatus.finished);
      await mark(h, 'gs13', ProgressTaskStatus.started);
    });
    h.quests.chooseQuest('gs13');
    await pumpQuests(tester, h.quests, inspector: true);
    for (final word in [
      'Gunsmith Part 13',
      'Mechanic',
      'Kappa: required',
      'Lightkeeper: not required',
      'Started · Set by hand',
      'Clear',
      'Undo last change',
      '12 known quests before this one',
      'Unlocks',
      'needs it finished',
      'Rewards',
      'On start',
      'On finish',
      '×1',
      '×3',
    ]) {
      expect(_inside(word), findsOneWidget, reason: word);
    }
    final positions = [
      for (var i = 1; i <= 12; i++)
        tester.getTopLeft(find.byKey(ValueKey('quest-inspector-path-gs$i'))).dy,
    ];
    expect(positions, orderedEquals([...positions]..sort()));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('quest-inspector-path-gs1')),
        matching: find.text('Finished'),
      ),
      findsOneWidget,
    );
    expect(_inside('needed finished'), findsNWidgets(12));
    expect(_inside('Gunsmith Part 14'), findsOneWidget);
    expect(_inside('MS2000 marker'), findsNWidgets(2));
    expect(
      find.descendant(of: _inspector, matching: find.textContaining('loyalty')),
      findsNothing,
    );
  });

  testWidgets('quest-tree: Unknown flags and rewards', (tester) async {
    final h = _rig();
    await tester.runAsync(
      () => h.start(
        questSnapshot(tasks: [quest('unknown', finish: null)]),
        attach: true,
      ),
    );
    h.quests.chooseQuest('unknown');
    await pumpQuests(tester, h.quests, inspector: true);
    expect(_inside('Kappa: not checked'), findsOneWidget);
    expect(_inside('Lightkeeper: not checked'), findsOneWidget);
    expect(_inside('Finish rewards are not known'), findsOneWidget);
    expect(_inside('None'), findsOneWidget);
  });

  testWidgets('quest-tree: Reward item missing from item data', (tester) async {
    final h = _rig();
    await tester.runAsync(
      () => h.start(
        questSnapshot(
          tasks: [
            quest(
              'unknown',
              start: [const CatalogItemReward(itemId: 'missing')],
            ),
          ],
        ),
        attach: true,
      ),
    );
    h.quests.chooseQuest('unknown');
    await pumpQuests(tester, h.quests, inspector: true);
    expect(_inside('Item not in item data'), findsOneWidget);
    expect(_inside('amount unknown'), findsOneWidget);
  });

  testWidgets('quest-tree: Unknown prerequisites on the path', (tester) async {
    final h = _rig();
    await tester.runAsync(
      () => h.start(
        questSnapshot(
          tasks: [
            quest('root', name: 'Unknown Root', prerequisites: null),
            quest('leaf', prerequisites: [needs('root')]),
          ],
        ),
        attach: true,
      ),
    );
    h.quests.chooseQuest('leaf');
    await pumpQuests(tester, h.quests, inspector: true);
    expect(
      _inside('Prerequisites not known for: Unknown Root'),
      findsOneWidget,
    );
    h.quests.chooseQuest('root');
    await tester.pumpAndSettle();
    expect(
      _inside("This quest's prerequisites are not known."),
      findsOneWidget,
    );
    expect(_inside('Nothing; this quest has no prerequisite'), findsNothing);
  });

  testWidgets('quest-tree: Prerequisite needing a status other than finished', (
    tester,
  ) async {
    final h = _rig();
    await tester.runAsync(
      () => h.start(
        questSnapshot(
          tasks: [
            quest('root'),
            quest(
              'active',
              prerequisites: [
                needs('root', [TaskStatus.active]),
              ],
            ),
            quest(
              'unknown',
              prerequisites: [
                needs('root', [TaskStatus.unknown]),
              ],
            ),
          ],
        ),
        attach: true,
      ),
    );
    h.quests.chooseQuest('root');
    await pumpQuests(tester, h.quests, inspector: true);
    expect(_inside('needs it active'), findsOneWidget);
    expect(_inside('status not known'), findsOneWidget);
    expect(
      h.quests.view!.edges.firstWhere((e) => e.to == 'active').dashed,
      isTrue,
    );
  });

  testWidgets('quest-tree: Path needs different statuses', (tester) async {
    final h = _rig();
    await tester.runAsync(
      () => h.start(
        questSnapshot(
          tasks: [
            quest('chemical', name: 'Chemical Part 4'),
            quest(
              'loyalty',
              name: 'Loyalty Buyout',
              prerequisites: [
                needs('chemical', [TaskStatus.failed]),
              ],
            ),
            quest(
              'curiosity',
              name: 'Out of Curiosity',
              prerequisites: [
                needs('chemical', [TaskStatus.active]),
              ],
            ),
            quest(
              'later',
              prerequisites: [needs('loyalty'), needs('curiosity')],
            ),
          ],
        ),
        attach: true,
      ),
    );
    h.quests.chooseQuest('later');
    await pumpQuests(tester, h.quests, inspector: true);
    expect(
      _inside(
        'Loyalty Buyout needs it failed; Out of Curiosity needs it active',
      ),
      findsOneWidget,
    );
    expect(_inside('3 known quests before this one'), findsOneWidget);
    expect(
      find.descendant(
        of: _inspector,
        matching: find.textContaining('unfinished'),
      ),
      findsNothing,
    );
  });

  testWidgets('a path row not in the canvas opens its owning trader', (
    tester,
  ) async {
    final h = _rig();
    await tester.runAsync(
      () => h.start(
        questSnapshot(
          traders: traders,
          tasks: [
            quest('earliest', name: 'Earliest'),
            quest('first', prerequisites: [needs('earliest')]),
            quest(
              'chosen',
              trader: 'mechanic',
              prerequisites: [needs('first')],
            ),
          ],
        ),
        attach: true,
      ),
    );
    h.quests.chooseQuest('chosen');
    await pumpQuests(tester, h.quests, inspector: true);
    expect(node('earliest'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('quest-inspector-path-earliest')),
    );
    await tester.pumpAndSettle();
    expect(node('earliest').hitTestable(), findsOneWidget);
    expect(h.quests.selectedId, 'earliest');
  });

  testWidgets('no selection, then reward-only details grouped by trader', (
    tester,
  ) async {
    final h = _rig();
    await tester.runAsync(
      () => h.start(
        questSnapshot(
          traders: traders,
          items: [marker],
          tasks: [
            quest(
              'm',
              name: 'Mechanic job',
              trader: 'mechanic',
              finish: [const CatalogItemReward(itemId: 'marker')],
            ),
            quest(
              't',
              name: 'Therapist job',
              start: [const CatalogItemReward(itemId: 'marker', quantity: 2)],
            ),
          ],
        ),
        attach: true,
      ),
    );
    await pumpQuests(tester, h.quests, inspector: true);
    expect(_inside('No quest selected'), findsOneWidget);
    h.quests.chooseReward('marker');
    await tester.pumpAndSettle();
    expect(_inside('No quest selected'), findsNothing);
    expect(
      tester.getTopLeft(_inside('Therapist')).dy,
      lessThan(tester.getTopLeft(_inside('Mechanic')).dy),
    );
    expect(_inside('On start · ×2'), findsOneWidget);
    expect(_inside('On finish · amount unknown'), findsOneWidget);
    expect(
      find.descendant(
        of: _inspector,
        matching: find.textContaining('Stock unlocks are not counted.'),
      ),
      findsOneWidget,
    );
  });
}
