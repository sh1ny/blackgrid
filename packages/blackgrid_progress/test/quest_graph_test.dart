import 'package:blackgrid_progress/blackgrid_progress.dart';
import 'package:test/test.dart';

import 'support/quest_graph_fixture.dart';

void main() {
  late List<QuestGraphFixture> fixtures;
  setUpAll(() => fixtures = QuestGraphFixture.loadAll());

  test('trader views preserve every source quest and prerequisite row', () {
    for (final fixture in fixtures) {
      final tasks = fixture.tasks;
      final graph = QuestGraph(fixture.parseCatalog());
      final byTrader = <String, List<Map<String, dynamic>>>{};
      for (final task in tasks.values) {
        byTrader.putIfAbsent(task['trader'] as String, () => []).add(task);
      }
      for (final MapEntry(key: trader, value: local) in byTrader.entries) {
        final view = graph.forTrader(trader);
        final expected = [
          for (final task in local)
            for (final row in _rows(task))
              [row['task'], task['id'], row['status']],
        ];
        expect(
          view.localTasks.map((task) => task.id),
          local.map((task) => task['id']),
          reason: '${fixture.route}: $trader',
        );
        expect(
          [
            for (final edge in view.edges)
              [
                edge.requirement.taskId,
                edge.dependentTaskId,
                edge.requirement.rawStatuses,
              ],
          ],
          expected,
          reason: '${fixture.route}: $trader',
        );
        expect(
          view.externalPrerequisites.map((task) => task.id),
          unorderedEquals({
            for (final task in local)
              for (final parent in _parents(task))
                if (tasks[parent]!['trader'] != trader) parent,
          }),
          reason: '${fixture.route}: $trader',
        );
      }
    }
  });

  test('keeps a cross-trader prerequisite in the dependent trader view', () {
    final graph = _graph([
      _task('a'),
      _task(
        'b',
        traderId: 'other',
        prerequisites: [
          TaskPrerequisite(
            taskId: 'a',
            statuses: [TaskStatus.active, TaskStatus.unknown],
            rawStatuses: ['active', 'expired'],
          ),
        ],
      ),
    ]);
    final dependent = graph.forTrader('other');
    expect(dependent.localTasks.map((task) => task.id), ['b']);
    expect(dependent.externalPrerequisites.map((task) => task.id), ['a']);
    final edge = dependent.edges.single;
    expect(edge.dependentTaskId, 'b');
    expect(edge.requirement.taskId, 'a');
    expect(edge.requirement.statuses, [TaskStatus.active, TaskStatus.unknown]);
    expect(edge.requirement.rawStatuses, ['active', 'expired']);
    final prerequisite = graph.forTrader('trader-a');
    expect(prerequisite.localTasks.map((task) => task.id), ['a']);
    expect(prerequisite.edges, isEmpty);
  });

  test('returns an empty view for a trader without quests', () {
    final view = _graph([_task('a')]).forTrader('missing');
    expect(view.localTasks, isEmpty);
    expect(view.externalPrerequisites, isEmpty);
    expect(view.edges, isEmpty);
  });

  test('keeps quests without a trader in the unassigned view', () {
    final graph = _graph([_task('free', traderId: null)]);
    expect(graph.forTrader(null).localTasks.map((task) => task.id), ['free']);
  });

  test('every frozen unlock path is complete and prerequisite first', () {
    for (final fixture in fixtures) {
      final tasks = fixture.tasks;
      final graph = QuestGraph(fixture.parseCatalog());
      for (final target in tasks.keys) {
        final reason = '${fixture.route}: $target';
        final expected = _reachablePrerequisites(tasks, target);
        final path = graph.unlockPath(target)!;
        expect(path.taskIds, unorderedEquals(expected), reason: reason);
        expect(path.uncheckedTaskIds, {
          for (final id in [target, ...expected])
            if (tasks[id]!['taskRequirements'] is! List<Object?>) id,
        }, reason: reason);
        final order = {
          for (var i = 0; i < path.taskIds.length; i++) path.taskIds[i]: i,
        };
        for (final taskId in expected) {
          for (final parent in _parents(tasks[taskId]!)) {
            expect(
              order[parent],
              lessThan(order[taskId]!),
              reason: '$parent precedes $taskId ($reason)',
            );
          }
        }
      }
    }
  });

  test(
    'deduplicates a shared ancestor and reports its unknown prerequisites',
    () {
      final graph = _graph([
        _task('d', prerequisites: [_requires('b'), _requires('c')]),
        _task('c', prerequisites: [_requires('a')]),
        _task('b', traderId: 'other', prerequisites: [_requires('a')]),
        _task('a', prerequisites: null),
      ]);
      final path = graph.unlockPath('d')!;
      expect(path.taskIds, unorderedEquals(['a', 'b', 'c']));
      expect(path.taskIds.first, 'a');
      expect(path.uncheckedTaskIds, {'a'});
      expect(graph.unlockPath('d')!.taskIds, path.taskIds);
    },
  );

  test('reports unknown prerequisites on the target itself', () {
    final graph = _graph([_task('a', prerequisites: null)]);
    final path = graph.unlockPath('a')!;
    expect(path.taskIds, isEmpty);
    expect(path.uncheckedTaskIds, {'a'});
  });

  test('distinguishes a root path from an unknown target', () {
    final graph = _graph([_task('a')]);
    final root = graph.unlockPath('a')!;
    expect(root.taskIds, isEmpty);
    expect(root.uncheckedTaskIds, isEmpty);
    expect(graph.unlockPath('missing'), isNull);
  });

  test('returns only direct unlocks with their accepted statuses', () {
    final graph = _graph([
      _task('d', prerequisites: [_requires('b')]),
      _task('b', prerequisites: [_requires('a')]),
      _task(
        'c',
        traderId: 'other',
        prerequisites: [_requires('a', TaskStatus.failed)],
      ),
      _task('a'),
    ]);
    final unlocks = graph.directUnlocks('a');
    expect(unlocks.map((edge) => edge.dependentTaskId), ['b', 'c']);
    expect(unlocks.last.requirement.statuses, [TaskStatus.failed]);
  });

  test('returns no direct unlocks for a leaf or unknown task', () {
    final graph = _graph([_task('a')]);
    expect(graph.directUnlocks('a'), isEmpty);
    expect(graph.directUnlocks('missing'), isEmpty);
  });

  test('all frozen source graphs are acyclic', () {
    for (final fixture in fixtures) {
      final tasks = fixture.tasks;
      final complete = <String>{};
      final visiting = <String>{};
      void visit(String id) {
        if (complete.contains(id)) return;
        expect(
          visiting.add(id),
          isTrue,
          reason: '${fixture.route}: cycle reaches $id',
        );
        for (final parent in _parents(tasks[id]!)) {
          visit(parent);
        }
        visiting.remove(id);
        complete.add(id);
      }

      for (final id in tasks.keys) {
        visit(id);
      }
      expect(complete, tasks.keys.toSet(), reason: fixture.route);
    }
  });

  test('rejects duplicate and dangling quest IDs', () {
    for (final (tasks, badId) in [
      ([_task('duplicate'), _task('duplicate')], 'duplicate'),
      (
        [
          _task('a', prerequisites: [_requires('missing')]),
        ],
        'missing',
      ),
    ]) {
      expect(
        () => _graph(tasks),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains(badId),
          ),
        ),
      );
    }
  });

  test('rejects disconnected cycles and self prerequisites', () {
    for (final tasks in [
      [
        _task('a', prerequisites: [_requires('a')]),
      ],
      [
        _task('root'),
        _task('a', prerequisites: [_requires('b')]),
        _task('b', prerequisites: [_requires('a')]),
      ],
    ]) {
      expect(() => _graph(tasks), throwsFormatException);
    }
  });

  test('preserves both prerequisite rows when the same pair repeats', () {
    final graph = _graph([
      _task('a'),
      _task(
        'b',
        prerequisites: [_requires('a'), _requires('a', TaskStatus.failed)],
      ),
    ]);
    expect(graph.directUnlocks('a').map((edge) => edge.requirement.statuses), [
      [TaskStatus.complete],
      [TaskStatus.failed],
    ]);
    expect(graph.unlockPath('b')!.taskIds, ['a']);
  });
}

Iterable<Map<String, Object?>> _rows(Map<String, dynamic> task) =>
    (task['taskRequirements'] as List<Object?>? ?? const [])
        .cast<Map<String, Object?>>();

Iterable<String> _parents(Map<String, dynamic> task) =>
    _rows(task).map((row) => row['task'] as String);

Set<String> _reachablePrerequisites(
  Map<String, Map<String, dynamic>> tasks,
  String target,
) {
  final ancestors = <String>{};
  final queue = [target];
  for (var i = 0; i < queue.length; i++) {
    for (final parent in _parents(tasks[queue[i]]!)) {
      if (ancestors.add(parent)) queue.add(parent);
    }
  }
  return ancestors;
}

CatalogTask _task(
  String id, {
  String? traderId = 'trader-a',
  Iterable<TaskPrerequisite>? prerequisites = const [],
}) => CatalogTask(
  id: id,
  name: id,
  traderId: traderId,
  prerequisites: prerequisites,
);

TaskPrerequisite _requires(
  String id, [
  TaskStatus status = TaskStatus.complete,
]) => TaskPrerequisite(
  taskId: id,
  statuses: [status],
  rawStatuses: [status.name],
);

QuestGraph _graph(List<CatalogTask> tasks) =>
    QuestGraph(ProgressCatalog(tasks: tasks, stations: const []));
