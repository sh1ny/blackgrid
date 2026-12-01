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

/// Catalog membership and the recorded finishes among required quests.
///
/// A null finished count means the player's current progress is unavailable.
typedef QuestGoalProgress = ({QuestGoalFlagCounts flags, int? finishedCount});

/// Independent progress toward Kappa and Lightkeeper.
typedef QuestGoalsProgress = ({
  QuestGoalProgress kappa,
  QuestGoalProgress lightkeeper,
});

/// Counts Kappa and Lightkeeper membership without reading player progress.
///
/// Each goal counts a missing flag as unchecked, not as not required.
QuestGoalCounts countQuestGoalFlags(ProgressCatalog catalog) {
  final goals = countQuestGoalProgress(catalog, isFinished: null);
  return (kappa: goals.kappa.flags, lightkeeper: goals.lightkeeper.flags);
}

/// Counts recorded finishes toward each goal's known requirements.
///
/// Pass a null [isFinished] when the current mode's progress is unavailable.
/// A goal with an unknown flag never counts a finish toward that goal.
QuestGoalsProgress countQuestGoalProgress(
  ProgressCatalog catalog, {
  required bool Function(String taskId)? isFinished,
}) {
  var kappaRequired = 0;
  var kappaUnchecked = 0;
  var lightkeeperRequired = 0;
  var lightkeeperUnchecked = 0;
  var kappaFinished = 0;
  var lightkeeperFinished = 0;
  for (final task in catalog.tasks) {
    final kappa = task.kappaRequired;
    final lightkeeper = task.lightkeeperRequired;
    if ((kappa == true || lightkeeper == true) &&
        isFinished?.call(task.id) == true) {
      if (kappa == true) kappaFinished++;
      if (lightkeeper == true) lightkeeperFinished++;
    }
    if (kappa == true) {
      kappaRequired++;
    } else if (kappa == null) {
      kappaUnchecked++;
    }
    if (lightkeeper == true) {
      lightkeeperRequired++;
    } else if (lightkeeper == null) {
      lightkeeperUnchecked++;
    }
  }
  final count = catalog.tasks.length;
  return (
    kappa: (
      flags: (
        requiredCount: kappaRequired,
        notRequiredCount: count - kappaRequired - kappaUnchecked,
        uncheckedCount: kappaUnchecked,
      ),
      finishedCount: isFinished == null ? null : kappaFinished,
    ),
    lightkeeper: (
      flags: (
        requiredCount: lightkeeperRequired,
        notRequiredCount: count - lightkeeperRequired - lightkeeperUnchecked,
        uncheckedCount: lightkeeperUnchecked,
      ),
      finishedCount: isFinished == null ? null : lightkeeperFinished,
    ),
  );
}

/// The next loyalty level and its catalog thresholds.
///
/// Unknown thresholds are null. Standing is never verified by this query.
typedef TraderLoyaltyTarget = ({
  int level,
  int? playerLevel,
  double? uncheckedStanding,
});

/// A trader's recorded level and requirements for the next listed level.
///
/// A null current level means it is unknown. A known current level without
/// a target is the highest listed level.
typedef TraderLoyaltyProgress = ({
  int? currentLevel,
  TraderLoyaltyTarget? next,
});

/// Finds the next rank after [recordedLevel] without inferring any progress.
TraderLoyaltyProgress traderLoyaltyProgress(
  CatalogTraderLevels trader,
  int? recordedLevel,
) {
  final levels = trader.levels;
  if (recordedLevel == null || levels == null) {
    return (currentLevel: null, next: null);
  }
  final index = levels.indexOf(recordedLevel);
  if (index < 0) return (currentLevel: null, next: null);
  if (index == levels.length - 1) {
    return (currentLevel: recordedLevel, next: null);
  }
  final next = levels[index + 1];
  final requirements = trader.levelRequirements[next];
  return (
    currentLevel: recordedLevel,
    next: (
      level: next,
      playerLevel: requirements?.playerLevel,
      uncheckedStanding: requirements?.standing,
    ),
  );
}
