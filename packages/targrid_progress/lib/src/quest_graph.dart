import 'dart:collection';

import 'edition_rules.dart';
import 'edition_table.dart';
import 'player_progress.dart';
import 'progress_catalog.dart';
import 'task_availability.dart';
import 'task_rules.dart';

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
    return QuestGraph._(catalog, {
      for (final MapEntry(:key, :value) in traders.entries) key: value.freeze(),
    }, unlocks);
  }

  QuestGraph._(this._catalog, this._traders, this._unlocks);

  final ProgressCatalog _catalog;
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
    final tasks = _catalog.tasksById;
    final target = tasks[taskId];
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
        if (visited.add(parentId)) walk.add(_TaskVisit(tasks[parentId]!));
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

  /// Explains unfinished quests in catalog order using current [progress].
  ///
  /// Includes locked and started quests, and omits finished and permanently
  /// failed quests. Supply the [mode] and [progress] of the graph's catalog.
  List<QuestSuggestion> suggest(
    ProgressMode mode,
    PlayerProgress progress, {
    EditionTable table = editionTable,
  }) {
    final tasks = _catalog.tasksById;
    return UnmodifiableListView([
      for (final result in evaluateTasks(
        _catalog,
        mode,
        progress,
        table: table,
      ))
        if (result.status != AvailabilityStatus.done)
          QuestSuggestion._(
            tasks[result.taskId]!,
            result,
            directUnlocks(result.taskId),
            hasLightkeeperRequirements: _catalog.hasLightkeeperRequirements,
          ),
    ]);
  }
}

/// Whether the catalog says a quest is required for a progression goal.
enum QuestGoalMembership {
  /// The quest counts toward the goal.
  required,

  /// The quest does not count toward the goal.
  notRequired,

  /// The catalog does not say whether the quest counts toward the goal.
  unchecked,
}

/// Whether the quest's availability gates allow it to be pursued now.
enum QuestFinishNow {
  /// The quest is started or its start gates are known to pass.
  finishable,

  /// A checked reason blocks taking the quest.
  blocked,

  /// The rules lack a fact needed to confirm that the quest can be taken.
  unchecked,
}

/// Reasons to pursue or wait on an unfinished quest in this progress snapshot.
final class QuestSuggestion {
  QuestSuggestion._(
    this.task,
    this.availability,
    this.directUnlocks, {
    required bool hasLightkeeperRequirements,
  }) : lightkeeper = _goalMembership(
         hasLightkeeperRequirements ? task.lightkeeperRequired : null,
       );

  /// The quest described by these reasons.
  final CatalogTask task;

  /// The checked and unchecked task-availability reasons.
  final TaskAvailability availability;

  /// The known direct dependents and the statuses each one accepts.
  ///
  /// An edge does not mean the dependent quest is available now.
  final List<QuestDependency> directUnlocks;

  /// Whether this quest counts toward Kappa.
  QuestGoalMembership get kappa => _goalMembership(task.kappaRequired);

  /// Whether this quest counts toward Lightkeeper in the mode's catalog.
  ///
  /// Unchecked when there is no affirmative Lightkeeper flag in the catalog.
  final QuestGoalMembership lightkeeper;

  /// The quest's readiness under the availability gates.
  ///
  /// A finishable quest can be taken or is already started; this does not
  /// certify objectives, inventory, or the ability to turn it in.
  QuestFinishNow get finishNow {
    if (availability.checked.isNotEmpty) return QuestFinishNow.blocked;
    return availability.status == AvailabilityStatus.available &&
            availability.unchecked.isEmpty
        ? QuestFinishNow.finishable
        : QuestFinishNow.unchecked;
  }
}

QuestGoalMembership _goalMembership(bool? required) => switch (required) {
  true => QuestGoalMembership.required,
  false => QuestGoalMembership.notRequired,
  null => QuestGoalMembership.unchecked,
};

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
