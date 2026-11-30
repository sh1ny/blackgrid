import 'package:blackgrid/ui/quests/quest_navigation.dart';
import 'package:blackgrid/ui/quests/quest_tree_layout.dart';
import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/quest_test_rig.dart';
import 'quest_widget_harness.dart';

QuestViewInput _view(List<CatalogTask> tasks) {
  final graph = QuestGraph(ProgressCatalog(tasks: tasks, stations: []));
  return QuestViewInput.fromTraderGroups(
    [graph.forTrader('therapist')],
    catalogOrder: {for (final (i, task) in tasks.indexed) task.id: i},
  );
}

void main() {
  test('quest-tree: Moving along a chain', () {
    final view = _view([
      quest('root'),
      quest('near', prerequisites: [needs('root')]),
      quest('far', prerequisites: [needs('root')]),
      quest('unrelated'),
    ]);
    const node = Size(188, 48);
    final chain = layoutTraderQuests(view, node: node);
    final grid = layoutStandaloneGrid(
      chain.gridIds,
      node: node,
      paneWidth: 640,
      top: chain.gridTop,
    );
    final nav = QuestNavigation({...chain.nodes, ...grid.nodes}, view.edges);
    expect(nav.first, 'root');
    expect(nav.move('root', QuestMove.right), 'near');
    expect(nav.move('far', QuestMove.left), 'root');
    expect(nav.move('far', QuestMove.home), 'root');
  });

  test('quest-tree: No neighbour', () {
    final nav = QuestNavigation({
      'one': const Rect.fromLTWH(16, 44, 188, 48),
    }, const []);
    for (final move in [
      QuestMove.up,
      QuestMove.down,
      QuestMove.left,
      QuestMove.right,
    ]) {
      expect(nav.move('one', move), isNull);
    }
  });

  test('Down takes a total column-major order, not grid insertion order', () {
    final grid = layoutStandaloneGrid(
      ['a', 'b', 'c', 'd', 'e'],
      node: const Size(188, 48),
      paneWidth: 470,
      top: 16,
    );
    final nav = QuestNavigation(grid.nodes, const []);
    var id = nav.first;
    final visited = <String>[];
    while (id != null && visited.length <= grid.nodes.length) {
      visited.add(id);
      id = nav.move(id, QuestMove.down);
    }
    expect(visited, ['a', 'c', 'e', 'b', 'd']);
    expect(nav.move('e', QuestMove.right), 'd');
    expect(nav.move('b', QuestMove.left), 'a');
    expect(nav.move('a', QuestMove.end), 'd');
    expect(nav.move('d', QuestMove.up), 'b');
  });

  testWidgets('quest-tree: Every quest reachable', (tester) async {
    final h = QuestTestRig();
    addTearDown(h.close);
    await tester.runAsync(
      () => h.start(
        questSnapshot(tasks: [for (var i = 0; i < 8; i++) quest('q$i')]),
        attach: true,
      ),
    );
    await pumpQuests(tester, h.quests);
    await clickNode(tester, node('q1'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    final visited = [h.quests.focusedId];
    for (var i = 1; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      visited.add(h.quests.focusedId);
    }
    expect(visited, ['q0', 'q3', 'q6', 'q1', 'q4', 'q7', 'q2', 'q5']);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(h.quests.focusedId, visited.last);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(h.quests.selectedId, visited.last);
  });
}
