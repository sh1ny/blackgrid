import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:targrid_progress/targrid_progress.dart';

import '../../application/manual_progress_controller.dart';
import '../../application/quest_tree_controller.dart';
import '../../domain/catalog.dart';
import '../../domain/local_progress.dart';
import '../ember/ember_tokens.dart';
import '../ember/theme_access.dart';
import '../labels.dart';

/// Goal counts, manual Lightkeeper access and loyalty for the effective mode.
class QuestProgressView extends StatelessWidget {
  /// Creates the pane using the existing Quests progress projection.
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
              _Goal('Kappa', goals.kappa, note, questLabel: 'listed'),
              Text(
                "This count excludes trader loyalty, player level and Collector's item hand-ins.",
                style: note,
              ),
              const Divider(),
              _Goal(
                'Lightkeeper',
                catalog.hasLightkeeperRequirements ? goals.lightkeeper : null,
                note,
              ),
              _LightkeeperAccess(progress, note),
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
  const _Goal(this.name, this.goal, this.note, {this.questLabel = 'required'});

  final String name;
  final QuestGoalProgress? goal;
  final TextStyle note;
  final String questLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: EmberType.title),
        const SizedBox(height: EmberSpace.xs),
        if (goal case (:final flags, :final finishedCount)) ...[
          Text(
            finishedCount == null
                ? 'Finished quests unknown · ${flags.requiredCount} $questLabel quests'
                : '$finishedCount of ${flags.requiredCount} $questLabel quests finished',
            style: EmberType.control,
          ),
          Text('${flags.uncheckedCount} unchecked', style: note),
        ] else
          const Text(
            'Requirements unavailable for this mode',
            style: EmberType.control,
          ),
      ],
    );
  }
}

class _LightkeeperAccess extends StatelessWidget {
  const _LightkeeperAccess(this.progress, this.note);

  final ManualProgressController progress;
  final TextStyle note;

  @override
  Widget build(BuildContext context) {
    const target = playerLightkeeperAccessTarget;
    final current = progress.projectionCurrent;
    final event = current ? progress.winners[target] : null;
    final value = event?.value;
    final ready =
        current && progress.disabledReason == null && !progress.pending(target);
    final failure = current ? progress.failure(target) : null;
    final fence = progress.writeFence();
    final undo = event?.undoOf == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          type: MaterialType.transparency,
          child: CheckboxListTile(
            title: const Text(
              'I have Lightkeeper access',
              style: EmberType.control,
            ),
            subtitle: Text(
              !current
                  ? 'Access status unknown.'
                  : value is ProgressBoolean
                  ? 'Set by you. Targrid does not verify access.'
                  : 'Not set by you.',
              style: note,
            ),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            dense: true,
            value: value is ProgressBoolean && value.value,
            onChanged: ready
                ? (checked) => unawaited(
                    progress.setLightkeeperAccess(checked!, fence: fence),
                  )
                : null,
          ),
        ),
        if (event != null)
          OutlinedButton(
            onPressed: ready
                ? () => unawaited(
                    progress.undoOrRedo(
                      target,
                      shown: ShownChange(
                        fence: fence,
                        eventId: event.eventId,
                        undo: undo,
                      ),
                    ),
                  )
                : null,
            child: Text(undo ? 'Undo access change' : 'Redo access change'),
          ),
        if (failure != null)
          Text(
            'Not saved: $failure',
            style: note.copyWith(color: context.ember.errInk),
          ),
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
