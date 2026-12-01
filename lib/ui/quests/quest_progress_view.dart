import 'package:material_ui/material_ui.dart';
import 'package:targrid_progress/targrid_progress.dart';

import '../../application/manual_progress_controller.dart';
import '../../application/quest_tree_controller.dart';
import '../../domain/catalog.dart';
import '../../domain/local_progress.dart';
import '../ember/ember_tokens.dart';
import '../ember/theme_access.dart';
import '../labels.dart';

/// The effective mode's goal counts and next trader loyalty requirements.
class QuestProgressView extends StatelessWidget {
  /// Creates the read-only pane using the existing Quests progress projection.
  const QuestProgressView({
    super.key,
    required this.controller,
    required this.onOpenItemData,
  });

  /// Supplies the current catalog and recorded local progress.
  final QuestTreeController controller;

  /// Opens the catalog settings when the mode has no quest data.
  final VoidCallback onOpenItemData;

  bool _isFinished(String id) =>
      controller.recordedState(id) == ProgressTaskStatus.finished;

  @override
  Widget build(BuildContext context) {
    final progress = controller.progress;
    final catalog = progress.progressCatalog;
    if (catalog == null) {
      if (progress.mode == GameMode.unknown) {
        return const Center(child: Text('Choose a game mode'));
      }
      if (controller.catalogLoading) {
        return const Center(child: Text('Loading quest data'));
      }
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'No quest data for ${modeLabel(progress.mode)} yet',
              style: EmberType.title,
            ),
            OutlinedButton(
              onPressed: onOpenItemData,
              child: const Text('Open item data in Settings'),
            ),
          ],
        ),
      );
    }

    final current = progress.projectionCurrent;
    final goals = countQuestGoalProgress(
      catalog,
      isFinished: current ? _isFinished : null,
    );
    final traders = progress.traders;
    final unavailable = progress.progressUnavailableReason;
    final message = unavailable ?? (current ? null : 'Loading local progress…');
    final missingTraders =
        catalog.traders == null ||
        catalog.traders!.any((trader) => trader.levels == null);
    final note = EmberType.label.copyWith(color: context.ember.inkSecondary);

    return ListView.builder(
      key: const ValueKey('quest-progress-scroll'),
      padding: const EdgeInsets.all(14),
      itemCount: traders.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (message != null) ...[
                Text(message, style: note),
                const SizedBox(height: EmberSpace.sm),
              ],
              _Goal('Kappa', goals.kappa, note),
              const Divider(),
              _Goal('Lightkeeper', goals.lightkeeper, note),
              const Divider(),
              const Text('Trader loyalty', style: EmberType.title),
              if (missingTraders)
                Text('Some trader loyalty levels are not known', style: note)
              else if (traders.isEmpty)
                Text('No traders with multiple loyalty levels', style: note),
            ],
          );
        }
        final trader = traders[index - 1];
        return _Loyalty(
          key: ValueKey('quest-progress-trader-${trader.id}'),
          name: trader.name,
          loyalty: traderLoyaltyProgress(
            trader,
            current ? _recordedLoyalty(progress, trader.id) : null,
          ),
          note: note,
        );
      },
    );
  }
}

int? _recordedLoyalty(ManualProgressController progress, String id) =>
    switch (progress.value(
      ProgressTarget(
        kind: ProgressEntityKind.trader,
        id: id,
        field: ProgressField.loyalty,
      ),
    )) {
      ProgressInteger(:final value) => value,
      _ => null,
    };

class _Goal extends StatelessWidget {
  const _Goal(this.name, this.goal, this.note);

  final String name;
  final QuestGoalProgress goal;
  final TextStyle note;

  @override
  Widget build(BuildContext context) {
    final finished = goal.finishedCount;
    final required = goal.flags.requiredCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: EmberType.title),
        const SizedBox(height: EmberSpace.xs),
        Text(
          finished == null
              ? 'Finished quests unknown · $required required quests'
              : '$finished of $required required quests finished',
          style: EmberType.control,
        ),
        Text('${goal.flags.uncheckedCount} unchecked', style: note),
      ],
    );
  }
}

class _Loyalty extends StatelessWidget {
  const _Loyalty({
    super.key,
    required this.name,
    required this.loyalty,
    required this.note,
  });

  final String name;
  final TraderLoyaltyProgress loyalty;
  final TextStyle note;

  @override
  Widget build(BuildContext context) {
    final (:currentLevel, :next) = loyalty;
    final standing = next?.uncheckedStanding?.toStringAsFixed(2);
    return Padding(
      padding: const EdgeInsets.only(top: EmberSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: EmberType.uiHeading),
          Text('Current loyalty: ${currentLevel ?? 'Unknown'}', style: note),
          if (next != null) ...[
            Text('Next loyalty: ${next.level}', style: note),
            Text('Player level: ${next.playerLevel ?? 'Unknown'}', style: note),
            Text('Standing: ${standing ?? 'Unknown'} · Unchecked', style: note),
          ] else if (currentLevel != null)
            Text('No next loyalty level', style: note),
        ],
      ),
    );
  }
}
