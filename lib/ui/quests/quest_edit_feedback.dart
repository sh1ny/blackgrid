import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../application/quest_tree_controller.dart';

/// The menu and inspector's note for a usable progress projection.
const questEditHelp =
    'The game logs can change this later; the newest change wins.';

/// Why this displayed quest cannot be edited right now, if it cannot.
String? questEditDisabledReason(QuestTreeController q, String questId) =>
    q.progress.disabledReason ??
    (!q.projectionCurrent ? 'Progress is updating.' : null) ??
    (q.saving(questId) ? 'Saving…' : null);

/// Presents the outcome of the same fenced edit path from either surface.
void showQuestEditResult(
  BuildContext context,
  QuestTreeController controller,
  Future<QuestEditNotice?> result,
) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger != null) unawaited(_show(messenger, controller, result));
}

Future<void> _show(
  ScaffoldMessengerState messenger,
  QuestTreeController controller,
  Future<QuestEditNotice?> result,
) async {
  final notice = await result;
  if (notice == null || !messenger.mounted) return;
  final retry = notice.retry;
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      content: Text(notice.message),
      duration: retry == null
          ? const Duration(seconds: 4)
          : const Duration(seconds: 8),
      persist: false,
      action: retry == null
          ? null
          : SnackBarAction(
              label: 'Retry',
              onPressed: () => unawaited(
                _show(messenger, controller, controller.retrySave(retry)),
              ),
            ),
    ),
  );
}
