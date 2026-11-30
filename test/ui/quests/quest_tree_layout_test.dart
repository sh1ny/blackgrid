import 'dart:ui';

import 'package:blackgrid/ui/quests/quest_tree_layout.dart';
import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/quest_tree_fixtures.dart';

const _node = Size(188, 44);
const _mechanic = '5a7c2eca46aef81a7ca2145d';
const _ref = '6617beeaa9cfa777ca915b7c';

CatalogTask _task(
  String id, [
  List<String> parents = const [],
  String? trader = 't',
]) => CatalogTask(
  id: id,
  name: id,
  traderId: trader,
  prerequisites: [
    for (final parent in parents)
      TaskPrerequisite(taskId: parent, statuses: [TaskStatus.complete]),
  ],
);

QuestViewInput _view(ProgressCatalog catalog, Iterable<String?> traderIds) {
  final graph = QuestGraph(catalog);
  return QuestViewInput.fromTraderGroups(
    traderIds.map(graph.forTrader),
    catalogOrder: {
      for (var i = 0; i < catalog.tasks.length; i++) catalog.tasks[i].id: i,
    },
  );
}

QuestViewInput _synthetic(
  List<CatalogTask> tasks, [
  List<String?> groups = const ['t'],
]) => _view(ProgressCatalog(tasks: tasks, stations: const []), groups);

QuestChainLayout _chains(QuestViewInput view) =>
    layoutTraderQuests(view, node: _node);

QuestStandaloneLayout _grid(QuestChainLayout chains, double width) =>
    layoutStandaloneGrid(
      chains.gridIds,
      node: _node,
      paneWidth: width,
      top: chains.gridTop,
    );

void main() {
  late Map<String, ProgressCatalog> fixtures;
  setUpAll(() => fixtures = questTreeFixtures());

  test('quest-tree: Prerequisite order in a chain', () {
    final catalog = fixtures['regular']!;
    final view = _view(catalog, [_mechanic]);
    final chain = _chains(view);
    final gunsmith = <int, String>{};
    final part = RegExp(r'^gunsmith-master-part-(\d+)$');
    for (final id in view.localIds) {
      final match = part.firstMatch(
        catalog.tasksById[id]!.normalizedName ?? '',
      );
      if (match != null) gunsmith[int.parse(match[1]!)] = id;
    }
    expect(gunsmith.keys, containsAll(List.generate(13, (i) => i + 1)));
    for (var i = 1; i < 13; i++) {
      expect(
        chain.nodes[gunsmith[i]]!.left,
        lessThan(chain.nodes[gunsmith[i + 1]]!.left),
      );
    }
    expect(view.localIds, hasLength(72));
    expect(view.externalIds, hasLength(2));
    expect(chain.gridIds, hasLength(42));
    expect(_chains(_view(catalog, [_ref])).largestChainSize, 18);
  });

  test('chains are stacked by size and then catalog order', () {
    final layout = _chains(
      _synthetic([
        _task('early'),
        _task('early-end', ['early']),
        _task('late'),
        _task('late-end', ['late']),
        _task('large'),
        _task('large-middle', ['large']),
        _task('large-end', ['large-middle']),
      ]),
    );
    final nodes = layout.nodes;
    expect(nodes['large']!.top, layout.band!.bottom);
    expect(nodes['early']!.top - nodes['large']!.bottom, 28);
    expect(nodes['late']!.top - nodes['early']!.bottom, 28);
  });

  test('quest-tree: Standalone quests', () {
    final layout = _chains(
      _synthetic([
        _task('first'),
        _task('source'),
        _task('dependent', ['source']),
        for (var i = 2; i <= 6; i++) _task('standalone-$i'),
      ]),
    );
    final narrow = _grid(layout, 930);
    final wide = _grid(layout, 1260);
    expect(narrow.nodes.keys, [
      'first',
      for (var i = 2; i <= 6; i++) 'standalone-$i',
    ]);
    expect(layout.nodes.keys, unorderedEquals(['source', 'dependent']));
    expect(
      narrow.nodes['standalone-5']!.top,
      greaterThan(narrow.nodes['first']!.top),
    );
    expect(wide.nodes['standalone-5']!.top, wide.nodes['first']!.top);
    expect(narrow.size.width, lessThanOrEqualTo(930));
    expect(narrow.band!.top - layout.nodes['source']!.bottom, 28);
  });

  test('quest-tree: Trader with no chains', () {
    final layout = _chains(_synthetic([_task('only')]));
    expect(layout.band, isNull);
    expect(layout.nodes, isEmpty);
    expect(layout.edges, isEmpty);
    expect(_grid(layout, 930).nodes['only']!.top, 44);
  });

  test('quest-tree: Only an external prerequisite', () {
    final view = _synthetic([
      _task('local', ['external']),
      _task('external', [], 'x'),
    ]);
    final layout = _chains(view);
    expect(view.externalIds, ['external']);
    expect(layout.chainQuestCount, 1);
    expect(layout.gridIds, isEmpty);
    expect(layout.edges.single.edge.from, 'external');
    expect(layout.edges.single.edge.to, 'local');
    expect(
      layout.nodes['external']!.right,
      lessThan(layout.nodes['local']!.left),
    );
  });

  test('quest-tree: Link between two groups under Other', () {
    final view = _synthetic(
      [
        _task('foreign', [], 'unlisted'),
        _task('no-trader', ['foreign'], null),
        _task('unused', [], 't'),
      ],
      [null, 'unlisted'],
    );
    final layout = _chains(view);
    expect(view.localIds, ['foreign', 'no-trader']);
    expect(view.externalIds, isEmpty);
    expect(layout.edges.single.edge.from, 'foreign');
    expect(layout.edges.single.edge.to, 'no-trader');
  });

  test(
    'external nodes are ordered by catalog position, not first reference',
    () {
      final view = _synthetic([
        _task('first', [], 'x'),
        _task('second', [], 'x'),
        _task('local', ['second', 'first']),
      ]);
      expect(view.externalIds, ['first', 'second']);
    },
  );

  test(
    'duplicate prerequisite pairs count once; all rows determine dashing',
    () {
      for (final (other, dashed) in <(List<TaskStatus>?, bool)>[
        ([TaskStatus.failed], true),
        ([TaskStatus.active, TaskStatus.complete], false),
        ([TaskStatus.unknown], false),
        (null, false),
      ]) {
        final view = _synthetic([
          _task('a'),
          CatalogTask(
            id: 'b',
            name: 'b',
            traderId: 't',
            prerequisites: [
              TaskPrerequisite(taskId: 'a', statuses: [TaskStatus.active]),
              TaskPrerequisite(taskId: 'a', statuses: other),
            ],
          ),
        ]);
        final layout = _chains(view);
        expect(layout.gutterCrossings, 1);
        final edge = layout.edges.single.edge;
        expect(edge.statusRows, [
          [TaskStatus.active],
          other,
        ]);
        expect(edge.dashed, dashed);
      }
    },
  );

  test('quest-tree: Sparse long chain', () {
    final view = _synthetic([
      for (var i = 0; i < 100; i++)
        _task('q$i', [if (i != 0) 'q${i - 1}', if (i > 2) 'q1']),
    ]);
    expect(view.edges, hasLength(196));
    final layout = _chains(view);
    expect(layout.gutterCrossings, greaterThan(2000));
    expect(layout.linksOmitted, isTrue);
    expect(layout.edges, isEmpty);
    expect(layout.nodes, isEmpty);
    expect(_grid(layout, 930).nodes.keys, view.localIds);
  });

  test('quest-tree: Dense two-column view', () {
    final prerequisites = [for (var j = 0; j < 60; j++) 'p$j'];
    final view = _synthetic([
      for (final id in prerequisites) _task(id, [], 'external'),
      for (var i = 0; i < 40; i++) _task('q$i', prerequisites),
    ]);
    final layout = _chains(view);
    expect(layout.linksOmitted, isTrue);
    expect(layout.gutterCrossings, 2400);
    expect(layout.dummyCount, 0);
    expect(layout.edges, isEmpty);
    expect(layout.band, isNull);
    expect(view.localIds, hasLength(40));
    expect(view.externalIds, hasLength(60));
    expect(_grid(layout, 930).nodes.keys, [
      ...view.localIds,
      ...view.externalIds,
    ]);
  });

  test('the budget is inclusive at exactly 2,000 crossings', () {
    final parents = [for (var i = 0; i < 50; i++) 'p$i'];
    final layout = _chains(
      _synthetic([
        for (final p in parents) _task(p),
        for (var i = 0; i < 40; i++) _task('q$i', parents),
      ]),
    );
    expect(layout.gutterCrossings, 2000);
    expect(layout.linksOmitted, isFalse);
    expect(layout.edges, hasLength(2000));
  });

  test('quest-tree: Edge spanning several columns', () {
    final view = _synthetic([
      _task('a'),
      _task('b0', ['a']),
      _task('b1', ['a']),
      _task('b2', ['a']),
      _task('c0', ['b0']),
      _task('c2', ['b2']),
      _task('d', ['c0', 'b1', 'c2']),
    ]);
    final layout = _chains(view);
    final route = layout.edges.singleWhere(
      (e) => e.edge.from == 'b1' && e.edge.to == 'd',
    );
    final straight = route.segments.whereType<QuestStraightSegment>().single;
    expect(straight.slot.top - layout.nodes['c0']!.top, 56);
    expect(layout.nodes['c2']!.top - straight.slot.top, 56);
    expect(route.segments, [
      isA<QuestCubicSegment>(),
      isA<QuestStraightSegment>(),
      isA<QuestCubicSegment>(),
    ]);
    _assertGeometry(layout, 930);
  });

  test('all frozen views route every link without intersecting nodes', () {
    const expected = <String, List<(int, int)>>{
      'regular': [
        (6, 0),
        (7, 0),
        (9, 0),
        (9, 0),
        (3, 0),
        (2, 0),
        (7, 1),
        (2, 0),
        (9, 0),
        (6, 4),
        (4, 0),
      ],
      'pve': [
        (6, 0),
        (7, 0),
        (9, 0),
        (9, 0),
        (3, 0),
        (2, 0),
        (7, 1),
        (2, 0),
        (9, 0),
        (6, 4),
        (4, 0),
      ],
      'pvp-season': [
        (6, 0),
        (7, 0),
        (6, 0),
        (7, 0),
        (3, 0),
        (2, 0),
        (6, 1),
        (2, 0),
        (8, 0),
        (4, 0),
        (0, 0),
      ],
    };
    for (final MapEntry(key: route, value: catalog) in fixtures.entries) {
      final counts = expected[route]!;
      for (final (i, trader) in questFixtureTraders.keys.indexed) {
        final view = _view(catalog, [trader]);
        final layout = _chains(view);
        expect(
          (view.externalIds.length, layout.dummyCount),
          counts[i],
          reason: '$route ${questFixtureTraders[trader]}',
        );
        expect(
          layout.edges.map((e) => (e.edge.from, e.edge.to)),
          unorderedEquals(view.edges.map((e) => (e.from, e.to))),
        );
        _assertGeometry(layout, 930);
        _assertGeometry(layout, 1260);
      }
    }
  });
}

void _assertGeometry(QuestChainLayout chains, double paneWidth) {
  final grid = _grid(chains, paneWidth);
  final nodes = [...chains.nodes.values, ...grid.nodes.values];
  final bands = <Rect>[?chains.band, ?grid.band];
  for (var i = 0; i < nodes.length; i++) {
    for (var j = 0; j < i; j++) {
      expect(nodes[i].overlaps(nodes[j]), isFalse);
    }
    for (final band in bands) {
      expect(nodes[i].overlaps(band), isFalse);
    }
  }
  expect(grid.size.width, lessThanOrEqualTo(paneWidth));
  for (final route in chains.edges) {
    final from = chains.nodes[route.edge.from]!;
    final to = chains.nodes[route.edge.to]!;
    expect(from.right, lessThan(to.left));
    expect(route.segments.first.start, from.centerRight);
    expect(route.segments.last.end, to.centerLeft);
    for (final segment in route.segments) {
      switch (segment) {
        case QuestCubicSegment(
          :final start,
          :final control1,
          :final control2,
          :final end,
        ):
          expect(end.dx - start.dx, 64);
          expect((start.dx - 16 - _node.width) % 252, 0);
          expect((end.dx - 16) % 252, 0);
          for (final control in [control1, control2]) {
            expect(control.dx, allOf(greaterThan(start.dx), lessThan(end.dx)));
          }
        case QuestStraightSegment(:final start, :final end, :final slot):
          expect(start, slot.centerLeft);
          expect(end, slot.centerRight);
          expect(start.dy - 1, greaterThan(slot.top));
          expect(start.dy + 1, lessThan(slot.bottom));
          expect(nodes.where(slot.overlaps), isEmpty);
      }
    }
    expect(route.arrow.tip, to.centerLeft);
    for (final base in [route.arrow.upper, route.arrow.lower]) {
      expect(base.dx, allOf(greaterThan(to.left - 64), lessThan(to.left)));
    }
  }
}
