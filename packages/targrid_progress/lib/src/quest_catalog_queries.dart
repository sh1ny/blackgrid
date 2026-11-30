import 'progress_catalog.dart';

/// Item rewards indexed by ID within a single mode's catalog.
final class QuestRewardIndex {
  /// Indexes start and finish item grants without building a prerequisite graph.
  factory QuestRewardIndex(ProgressCatalog catalog) {
    final byItem = <String, Map<String, CatalogTask>>{};
    for (final task in catalog.tasks) {
      _addGrants(byItem, task, task.startItemRewards);
      _addGrants(byItem, task, task.finishItemRewards);
    }
    return QuestRewardIndex._({
      for (final MapEntry(key: item, value: tasks) in byItem.entries)
        item: List<CatalogTask>.unmodifiable(tasks.values),
    });
  }

  QuestRewardIndex._(this._byItem);

  final Map<String, List<CatalogTask>> _byItem;

  /// Returns each quest granting [itemId] once, in catalog order.
  ///
  /// An unknown quantity does not hide a known item grant. The returned list
  /// is read-only and is empty for an item with no known grants.
  List<CatalogTask> questsRewarding(String itemId) =>
      _byItem[itemId] ?? const [];
}

void _addGrants(
  Map<String, Map<String, CatalogTask>> byItem,
  CatalogTask task,
  List<CatalogItemReward>? rewards,
) {
  if (rewards == null) return;
  for (final reward in rewards) {
    (byItem[reward.itemId] ??= {})[task.id] ??= task;
  }
}

/// Counts of true, false and unknown flags for one catalog goal.
typedef QuestGoalFlagCounts = ({
  int requiredCount,
  int notRequiredCount,
  int uncheckedCount,
});

/// Independent catalog flag counts for Kappa and Lightkeeper.
typedef QuestGoalCounts = ({
  QuestGoalFlagCounts kappa,
  QuestGoalFlagCounts lightkeeper,
});

/// Counts Kappa and Lightkeeper membership without reading player progress.
///
/// Each goal counts a missing flag as unchecked, not as not required.
QuestGoalCounts countQuestGoalFlags(ProgressCatalog catalog) {
  var kappaRequired = 0;
  var kappaUnchecked = 0;
  var lightkeeperRequired = 0;
  var lightkeeperUnchecked = 0;
  for (final task in catalog.tasks) {
    final kappa = task.kappaRequired;
    if (kappa == true) {
      kappaRequired++;
    } else if (kappa == null) {
      kappaUnchecked++;
    }
    final lightkeeper = task.lightkeeperRequired;
    if (lightkeeper == true) {
      lightkeeperRequired++;
    } else if (lightkeeper == null) {
      lightkeeperUnchecked++;
    }
  }
  final count = catalog.tasks.length;
  return (
    kappa: (
      requiredCount: kappaRequired,
      notRequiredCount: count - kappaRequired - kappaUnchecked,
      uncheckedCount: kappaUnchecked,
    ),
    lightkeeper: (
      requiredCount: lightkeeperRequired,
      notRequiredCount: count - lightkeeperRequired - lightkeeperUnchecked,
      uncheckedCount: lightkeeperUnchecked,
    ),
  );
}
