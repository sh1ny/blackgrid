import 'package:flutter/foundation.dart';

import '../domain/catalog.dart';
import '../domain/local_progress.dart';
import '../domain/local_progress_store.dart';
import '../domain/progress_wipe_store.dart';
import '../domain/quest_state_aliases.dart';

/// The mode, active wipe and effective-mode epoch captured for an operation.
typedef WriteScope = ({GameMode mode, String? cycleId, int modeEpoch});

/// The task register and identity pair displayed for a manual action.
typedef QuestUndoAnchor = ({
  ProgressTarget target,
  QuestStateAlias? shownAlias,
});

/// Restricts a queued edit to the mode and wipe for which it was offered.
final class ProgressWriteFence {
  /// Creates a fence for [scope] with a live check of its mode epoch.
  const ProgressWriteFence({
    required this.scope,
    required this.modeIsEffective,
  });

  /// The scope captured when the action was offered.
  final WriteScope scope;

  /// Whether the mode has remained effective since the scope was captured.
  final bool Function() modeIsEffective;

  /// The effective mode when the action was offered.
  GameMode get mode => scope.mode;

  /// The expected wipe ID, or `null` if the mode must still have no wipe.
  String? get cycleId => scope.cycleId;

  /// The effective-mode epoch when the action was offered.
  int get modeEpoch => scope.modeEpoch;
}

/// A consistent projection of one mode's active local progress cycle.
final class LocalProgressSnapshot {
  /// Creates a snapshot with an immutable copy of its winning events.
  LocalProgressSnapshot({
    required this.scope,
    required Map<ProgressTarget, ProgressEvent> winners,
  }) : winners = Map.unmodifiable(winners);

  /// The active cycle, or `null` when the mode has no wipe.
  final ProgressScope? scope;

  /// The winning event for each known register, including unset values.
  final Map<ProgressTarget, ProgressEvent> winners;
}

/// Serialized access to active local progress and manual edits.
abstract interface class LocalProgressAccess implements Listenable {
  /// Whether active wipes and the local device identity loaded successfully.
  bool get loaded;

  /// The initial load failure, or `null` when initialization did not fail.
  String? get loadError;

  /// A notification counter for changes to progress data or availability.
  int get progressRevision;

  /// The active wipe for each mode.
  Map<GameMode, ProgressWipe> get wipes;

  /// Modes whose active cycles are unavailable.
  Set<GameMode> get unavailableModes;

  /// Appends a manual event to the active wipe of [mode].
  ///
  /// If [fence] is present, the mode and active wipe must still match it
  /// when the queued write begins.
  Future<ProgressResult<ProgressEvent>> appendManual(
    GameMode mode,
    ProgressTarget target,
    ProgressValue value, {
    ProgressWriteFence? fence,
  });

  /// Compensates a current manual edit in the named active cycle.
  ///
  /// If [fence] is present, the mode and active wipe must still match it.
  /// If [questUndo] is present, its identity pair must still be current.
  Future<ProgressResult<ProgressEvent>> undo(
    GameMode mode,
    String cycleId,
    String targetEventId, {
    ProgressWriteFence? fence,
    QuestUndoAnchor? questUndo,
  });

  /// Reapplies the value removed by a current compensation as a new edit.
  ///
  /// If [fence] is present, the mode and active wipe must still match it.
  /// If [questUndo] is present, its identity pair must still be current.
  Future<ProgressResult<ProgressEvent>> redo(
    GameMode mode,
    String cycleId,
    String undoEventId, {
    ProgressWriteFence? fence,
    QuestUndoAnchor? questUndo,
  });

  /// Reads all current winners of the active wipe for [mode].
  Future<ProgressResult<LocalProgressSnapshot>> readCurrent(GameMode mode);
}
