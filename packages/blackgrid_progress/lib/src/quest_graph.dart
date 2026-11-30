import 'dart:collection';

import 'progress_catalog.dart';

/// A mode catalog's prerequisite graph, independent of player progress.
final class QuestGraph {
  /// Builds a graph without changing the supplied [catalog].
  ///
  /// Throws a [FormatException] for duplicate quest IDs, unresolved
  /// prerequisite IDs or cycles. Catalog parsing does not build this graph.
  factory QuestGraph(ProgressCatalog catalog) {
    if (catalog.tasks.length != catalog.tasksById.length) {
      final seen = <String>{};
      for (final task in catalog.tasks) {
        if (!seen.add(task.id)) {
          throw FormatException('Duplicate quest ID: ${task.id}');
        }
      }
    }

    final traders = <String?, _TraderViewBuilder>{};
    final unlocks = <String, List<QuestDependency>>{};
    final indegrees = <String, int>{};
    final ready = <String>[];
    for (final task in catalog.tasks) {
      final view = traders.putIfAbsent(task.traderId, _TraderViewBuilder.new);
      view.localTasks.add(task);
      final requirements = task.prerequisites;
      if (requirements == null || requirements.isEmpty) {
        ready.add(task.id);
        continue;
      }
      indegrees[task.id] = requirements.length;
      for (final requirement in requirements) {
        final parent = catalog.tasksById[requirement.taskId];
        if (parent == null) {
          throw FormatException(
            'Unresolved prerequisite ${requirement.taskId} for quest ${task.id}',
          );
        }
        final edge = QuestDependency._(task.id, requirement);
        view.edges.add(edge);
        (unlocks[parent.id] ??= []).add(edge);
        if (parent.traderId != task.traderId) {
          view.externalPrerequisites[parent.id] = parent;
        }
      }
    }

    for (var i = 0; i < ready.length; i++) {
      final outgoing = unlocks[ready[i]];
      if (outgoing == null) continue;
      for (final edge in outgoing) {
        final id = edge.dependentTaskId;
        final count = indegrees[id]! - 1;
        indegrees[id] = count;
        if (count == 0) ready.add(id);
      }
    }
    if (ready.length != catalog.tasks.length) {
      throw const FormatException('Quest prerequisites contain a cycle');
    }

    unlocks.updateAll((_, edges) => UnmodifiableListView(edges));
    return QuestGraph._(catalog.tasksById, {
      for (final MapEntry(:key, :value) in traders.entries) key: value.freeze(),
    }, unlocks);
  }

  QuestGraph._(this._tasks, this._traders, this._unlocks);

  final Map<String, CatalogTask> _tasks;
  final Map<String?, TraderQuestGraph> _traders;
  final Map<String, List<QuestDependency>> _unlocks;

  /// Returns the immutable view of quests assigned to [traderId].
  ///
  /// Pass null for quests with no known assigning trader. A view without local
  /// quests contains no external prerequisites or edges.
  TraderQuestGraph forTrader(String? traderId) =>
      _traders[traderId] ?? const TraderQuestGraph._([], [], []);

  /// Returns the full known prerequisite chain, or null for an unknown quest.
  ///
  /// Quest IDs are unique, prerequisites precede their dependents and the
  /// target is excluded. The path reports unknown prerequisite lists but does
  /// not evaluate whether the player can take the quest now.
  QuestUnlockPath? unlockPath(String taskId) {
    final target = _tasks[taskId];
    if (target == null) return null;
    final requirements = target.prerequisites;
    if (requirements == null) {
      return QuestUnlockPath._(const [], UnmodifiableSetView({taskId}));
    }
    if (requirements.isEmpty) return const QuestUnlockPath._([], {});

    final path = <String>[];
    Set<String>? unchecked;
    final visited = <String>{};
    final walk = [_TaskVisit(target)];
    while (walk.isNotEmpty) {
      final visit = walk.last;
      final task = visit.task;
      final prerequisites = task.prerequisites;
      if (prerequisites != null && visit.next < prerequisites.length) {
        final parentId = prerequisites[visit.next++].taskId;
        if (visited.add(parentId)) walk.add(_TaskVisit(_tasks[parentId]!));
        continue;
      }
      // A task is emitted after its own prerequisites, not on first discovery.
      if (prerequisites == null) (unchecked ??= {}).add(task.id);
      if (task.id != taskId) path.add(task.id);
      walk.removeLast();
    }
    return QuestUnlockPath._(
      UnmodifiableListView(path),
      unchecked == null ? const {} : UnmodifiableSetView(unchecked),
    );
  }

  /// Returns the prerequisite edges from [taskId] to immediate dependents.
  ///
  /// The edges are in dependent catalog order, include other traders and do
  /// not imply that a dependent is available now. An unknown quest has no edges.
  List<QuestDependency> directUnlocks(String taskId) =>
      _unlocks[taskId] ?? const [];
}

/// One prerequisite row linking a quest to its dependent quest.
final class QuestDependency {
  const QuestDependency._(this.dependentTaskId, this.requirement);

  /// The quest that requires another quest's status.
  final String dependentTaskId;

  /// The prerequisite quest and its accepted statuses, unchanged.
  final TaskPrerequisite requirement;
}

/// A trader's local quests and the prerequisites that lead to them.
final class TraderQuestGraph {
  const TraderQuestGraph._(
    this.localTasks,
    this.externalPrerequisites,
    this.edges,
  );

  /// The trader's quests in catalog order, including quests with no edges.
  final List<CatalogTask> localTasks;

  /// The unique prerequisite quests that belong outside this trader's view.
  final List<CatalogTask> externalPrerequisites;

  /// The edges into local quests, ordered by quest then prerequisite row.
  final List<QuestDependency> edges;
}

/// The known quest IDs that lead to a target and where the chain is unchecked.
final class QuestUnlockPath {
  const QuestUnlockPath._(this.taskIds, this.uncheckedTaskIds);

  /// The known prerequisite IDs, once each and before their dependents.
  final List<String> taskIds;

  /// The visited quests with unknown prerequisite lists, including the target.
  final Set<String> uncheckedTaskIds;
}

final class _TraderViewBuilder {
  final localTasks = <CatalogTask>[];
  final externalPrerequisites = <String, CatalogTask>{};
  final edges = <QuestDependency>[];

  TraderQuestGraph freeze() => TraderQuestGraph._(
    UnmodifiableListView(localTasks),
    List<CatalogTask>.unmodifiable(externalPrerequisites.values),
    UnmodifiableListView(edges),
  );
}

final class _TaskVisit {
  _TaskVisit(this.task);

  final CatalogTask task;
  var next = 0;
}
