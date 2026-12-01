import 'dart:async';

import 'package:targrid_progress/targrid_progress.dart';
import 'package:flutter/foundation.dart';

import '../data/quest_corrections.dart';
import '../domain/catalog.dart';
import '../domain/local_progress.dart';
import '../domain/local_progress_store.dart';
import '../domain/objective_progress.dart';
import '../domain/quest_state_aliases.dart';
import 'local_progress_access.dart';
import 'quest_checklist.dart';
import 'raid_timers_controller.dart';

/// The player level register.
const playerLevelTarget = ProgressTarget(
  kind: ProgressEntityKind.player,
  id: 'self',
  field: ProgressField.level,
);

/// The player faction register.
const playerFactionTarget = ProgressTarget(
  kind: ProgressEntityKind.player,
  id: 'self',
  field: ProgressField.faction,
);

/// The player edition register.
const playerEditionTarget = ProgressTarget(
  kind: ProgressEntityKind.player,
  id: 'self',
  field: ProgressField.edition,
);

/// The player's own report of Lightkeeper access in this wipe.
const playerLightkeeperAccessTarget = ProgressTarget(
  kind: ProgressEntityKind.player,
  id: 'self',
  field: ProgressField.lightkeeperAccess,
);

/// The kind of failure returned from a manual task edit.
enum FailureKind {
  /// The manual record shown by the control is no longer the winner.
  conflict,

  /// The store could not complete the operation.
  storage,
}

/// The result of a quest state edit or an undo or redo.
sealed class ProgressWriteOutcome {
  const ProgressWriteOutcome._();
}

/// The edit committed, possibly creating its wipe.
final class ProgressWritten extends ProgressWriteOutcome {
  /// Creates an outcome naming the scope of the committed event.
  const ProgressWritten(this.scope) : super._();

  /// The scope of the committed event.
  final ProgressScope scope;
}

/// A store operation failed after the edit was admitted.
final class ProgressWriteFailed extends ProgressWriteOutcome {
  /// Creates a failure for the scope the failed operation used.
  const ProgressWriteFailed(this.message, this.scope, this.kind) : super._();

  /// The failure text to show to the player.
  final String message;

  /// The submitting mode and epoch, with the wipe used by the operation.
  final WriteScope scope;

  /// Whether the operation failed because of a newer winner or a store error.
  final FailureKind kind;
}

/// The edit was not attempted because it could no longer be admitted or run.
final class ProgressWriteDropped extends ProgressWriteOutcome {
  /// Creates an outcome with no write and no user-visible failure.
  const ProgressWriteDropped() : super._();
}

/// The manual change and action displayed by an undo or redo control.
final class ShownChange {
  /// Captures the identity and action of a displayed manual change.
  const ShownChange({
    required this.fence,
    required this.eventId,
    required this.undo,
    this.questAlias,
  });

  /// The mode and active wipe in which the action was displayed.
  final ProgressWriteFence fence;

  /// The identity of the manual winner the action was offered for.
  final String eventId;

  /// Whether the displayed action compensates an edit rather than redoing it.
  final bool undo;

  /// The accepted quest pair the control saw, or null for a raw register.
  final QuestStateAlias? questAlias;
}

String _failureMessage(ProgressStoreFailure failure) => switch (failure) {
  ProgressInvalidInput(:final reason) => reason,
  ProgressIdentityConflict(:final reason) => reason,
  ProgressBusy() => 'Local progress is busy.',
  ProgressStorageFailure(:final reason) => reason,
  ProgressUnavailable(:final reason) => reason,
  ProgressStaleCursor() => 'Progress changed while it was being read.',
  ProgressUndoConflict() => 'This value changed; it now shows the latest.',
  ProgressScopeChanged() => 'The active progress scope has changed.',
};

/// Projects the effective mode's local progress and validates manual entries.
///
/// Reads are limited to one in flight while attached. Changes arriving during
/// that read are coalesced into one further read of the current mode.
class ManualProgressController extends ChangeNotifier {
  /// Creates a controller over the shared progress queue and effective mode.
  ///
  /// [questView] reads the optional derived catalog and task-state identities.
  ManualProgressController({
    required LocalProgressAccess access,
    required RaidTimerCatalogSource catalog,
    required this._modeChanges,
    required GameMode Function() effectiveMode,
    this._questView,
  }) : _access = access,
       _catalog = catalog,
       _effectiveMode = effectiveMode,
       _mode = effectiveMode(),
       _revision = access.progressRevision,
       _loaded = access.loaded,
       _loadError = access.loadError,
       _catalogMode = catalog.mode,
       _catalogSnapshot = catalog.snapshot {
    _unavailable = access.unavailableModes.contains(_mode);
    _access.addListener(_onAccess);
    _catalog.addListener(_onCatalog);
    _modeChanges.addListener(_onMode);
  }

  final LocalProgressAccess _access;
  final RaidTimerCatalogSource _catalog;
  final Listenable _modeChanges;
  final GameMode Function() _effectiveMode;
  final QuestCatalogView? Function()? _questView;
  GameMode _mode;
  int _modeEpoch = 0;
  int _revision;
  bool _loaded;
  String? _loadError;
  late bool _unavailable;
  GameMode _catalogMode;
  CatalogSnapshot? _catalogSnapshot;
  int _attachments = 0;
  int _generation = 0;
  int? _projectedGeneration;
  bool _disposed = false;
  bool _reading = false;
  bool _dirty = false;
  bool _loading = false;
  String? _readError;
  ProgressScope? _scope;
  Map<ProgressTarget, ProgressEvent> _rawWinners = const {};
  Map<ProgressTarget, ProgressEvent> _winners = const {};
  final Set<(GameMode, ProgressTarget)> _pending = {};
  // Registers that stay pending until a read begun after their write lands.
  final Map<(GameMode, ProgressTarget), int> _held = {};
  int _readsStarted = 0;
  ProgressCatalog? _indexedCatalog;
  Map<String, TaskObjective> _objectiveIndex = const {};
  final Map<(GameMode, ProgressTarget), _RowFailure> _failures = {};

  /// The current effective game mode.
  GameMode get mode => _mode;

  /// The scope of the most recently read projection.
  ProgressScope? get scope => _scope;

  /// The ID of the wipe a write would use now, if there is one.
  String? get activeCycleId => _access.wipes[_mode]?.cycleId;

  /// Whether the shown winners were read for the current mode and active wipe.
  bool get projectionCurrent =>
      _projectedGeneration == _generation &&
      _loaded &&
      !_unavailable &&
      _readError == null &&
      _scope?.cycleId == activeCycleId;

  /// The effective mode, active wipe and epoch used for new writes.
  WriteScope get writeScope =>
      (mode: _mode, cycleId: activeCycleId, modeEpoch: _modeEpoch);

  /// Captures a new fence, or rebuilds one for a retry of [scope].
  ProgressWriteFence writeFence([WriteScope? scope]) {
    final captured = scope ?? writeScope;
    return ProgressWriteFence(
      scope: captured,
      modeIsEffective: () =>
          !_disposed &&
          _mode == captured.mode &&
          _modeEpoch == captured.modeEpoch,
    );
  }

  /// The most recently read winners, joined across accepted quest identities.
  Map<ProgressTarget, ProgressEvent> get winners => _winners;

  /// Whether a projection read is in progress for the visible part.
  bool get loading => _loading;

  /// Whether the effective mode has an active wipe.
  bool get hasWipe => _access.wipes.containsKey(_mode);

  /// Why entries cannot currently be made, or `null` when they can.
  String? get disabledReason {
    if (_mode == GameMode.unknown) return 'Choose a game mode.';
    if (!_access.loaded && _access.loadError == null) {
      return 'Local progress is not loaded yet.';
    }
    return progressUnavailableReason;
  }

  /// Why progress cannot be read, excluding unknown mode and initial loading.
  String? get progressUnavailableReason {
    if (_mode == GameMode.unknown) return null;
    if (!_access.loaded) {
      final error = _access.loadError;
      return error == null
          ? null
          : 'Local progress could not be loaded: $error';
    }
    if (_access.unavailableModes.contains(_mode)) {
      return 'This wipe cannot be read.';
    }
    return _readError;
  }

  /// The progress catalog when its snapshot belongs to the effective mode.
  ProgressCatalog? get progressCatalog {
    final snapshot = _catalog.snapshot;
    if (_mode == GameMode.unknown ||
        _catalog.mode != _mode ||
        snapshot?.mode != _mode) {
      return null;
    }
    return _questView?.call()?.catalog ?? snapshot?.progressCatalog;
  }

  QuestStateAliases get _activeQuestAliases =>
      _catalog.mode == _mode && _catalog.snapshot?.mode == _mode
      ? _questView?.call()?.aliases ?? const QuestStateAliases.empty()
      : const QuestStateAliases.empty();

  /// The accepted identity pair a task-state control would display now.
  QuestStateAlias? questAliasForTarget(ProgressTarget target) =>
      _activeQuestAliases.forTarget(target);

  /// Traders with more than one known loyalty level.
  List<CatalogTraderLevels> get traders => List.unmodifiable(
    (progressCatalog?.traders ?? const <CatalogTraderLevels>[]).where(
      (trader) => (trader.levels?.length ?? 0) > 1,
    ),
  );

  /// The effective mode's known hideout stations.
  List<HideoutStation> get stations =>
      progressCatalog?.stations ?? const <HideoutStation>[];

  /// The edition identifiers supported by the availability rules.
  List<String> get editions => List.unmodifiable(editionTable.editions);

  /// Begins observing the current projection while a view is mounted.
  void attach() {
    if (_disposed) return;
    _attachments++;
    if (_attachments != 1) return;
    _generation++;
    _requestRead();
  }

  /// Stops projection reads when the last attached view is removed.
  void detach() {
    if (_attachments == 0) return;
    _attachments--;
    if (_attachments != 0) return;
    _generation++;
    _dirty = false;
    _loading = false;
    _scope = null;
    _rawWinners = const {};
    _winners = const {};
    _releaseHeld();
  }

  /// The winning value, or explicit unknown when no value has been recorded.
  ProgressValue value(ProgressTarget target) =>
      _winners[target]?.value ?? const ProgressUnset();

  /// The source label for a known value, if any.
  String? sourceLabel(ProgressTarget target) {
    final event = _winners[target];
    if (event == null || event.value is ProgressUnset) return null;
    return event.source == ProgressSource.log
        ? 'From game logs'
        : 'Set by hand';
  }

  /// The action offered for the current manual winner, if any.
  String? actionLabel(ProgressTarget target) {
    final event = _winners[target];
    if (event == null || event.source != ProgressSource.manual) return null;
    return event.undoOf == null ? 'Undo' : 'Redo';
  }

  /// Whether an action for this register and mode is in flight.
  bool pending(ProgressTarget target) => _pending.contains((_mode, target));

  /// The most recent action failure for this register and mode, if any.
  String? failure(ProgressTarget target) => _failures[(_mode, target)]?.message;

  /// Whether this known value can be cleared now.
  bool canClear(ProgressTarget target) =>
      disabledReason == null &&
      !pending(target) &&
      value(target) is! ProgressUnset;

  /// Sets a whole player level between 1 and 79.
  Future<void> setLevel(String input) async {
    final text = input.trim();
    final number = RegExp(r'^\d+$').hasMatch(text) ? int.tryParse(text) : null;
    if (number == null || number < 1 || number > 79) {
      _invalid(playerLevelTarget, 'Level must be from 1 to 79.');
      return;
    }
    await _append(playerLevelTarget, ProgressInteger(number));
  }

  /// Sets the player faction to `bear` or `usec`.
  Future<void> setFaction(String faction) async {
    if (faction != 'bear' && faction != 'usec') {
      _invalid(playerFactionTarget, 'Choose BEAR or USEC.');
      return;
    }
    await _append(playerFactionTarget, ProgressText(faction));
  }

  /// Sets a player edition from the reviewed edition table.
  Future<void> setEdition(String edition) async {
    if (!editionTable.editions.contains(edition)) {
      _invalid(playerEditionTarget, 'Choose a known edition.');
      return;
    }
    await _append(playerEditionTarget, ProgressText(edition));
  }

  /// Records self-reported Lightkeeper access in the displayed mode and wipe.
  Future<ProgressWriteOutcome> setLightkeeperAccess(
    bool hasAccess, {
    required ProgressWriteFence fence,
  }) async {
    if (!_admitsFence(fence)) return const ProgressWriteDropped();
    return _append(
      playerLightkeeperAccessTarget,
      ProgressBoolean(hasAccess),
      fence: fence,
    );
  }

  /// Sets a listed trader's loyalty to one of its known levels.
  Future<void> setLoyalty(String traderId, int level) async {
    final target = ProgressTarget(
      kind: ProgressEntityKind.trader,
      id: traderId,
      field: ProgressField.loyalty,
    );
    final available = progressCatalog?.traders;
    var valid = false;
    if (available != null) {
      for (final trader in available) {
        final levels = trader.levels;
        if (trader.id == traderId && levels != null && levels.length > 1) {
          valid = levels.contains(level);
          break;
        }
      }
    }
    if (!valid) {
      _invalid(target, 'Choose a known trader loyalty level.');
      return;
    }
    await _append(target, ProgressInteger(level));
  }

  /// Sets a listed station to not built or one of its catalog levels.
  Future<void> setStationLevel(String stationId, int level) async {
    final target = ProgressTarget(
      kind: ProgressEntityKind.station,
      id: stationId,
      field: ProgressField.level,
    );
    final station = progressCatalog?.stationsById[stationId];
    if (station == null ||
        (level != 0 && !station.levels.any((item) => item.level == level))) {
      _invalid(target, 'Choose a known station level.');
      return;
    }
    await _append(target, ProgressInteger(level));
  }

  /// The register an objective of the effective mode's catalog writes.
  ///
  /// This is the count register for a counter objective and the completion
  /// register for any other, or `null` when the catalog does not list the
  /// objective.
  ProgressTarget? objectiveTarget(String objectiveId) {
    final objective = _objective(objectiveId);
    if (objective == null) return null;
    return objectiveCounterTarget(objective) == null
        ? objectiveCompleteRegister(objectiveId)
        : objectiveCountRegister(objectiveId);
  }

  /// Whether a counter objective's count can move by [delta] now.
  ///
  /// This is `false` while entries are disabled, while the objective's last
  /// entry is still being read back, when the objective is not a counter, and
  /// when the new count would leave 0 to its target.
  bool canStepObjective(String objectiveId, int delta) {
    final objective = _objective(objectiveId);
    final goal = objective == null ? null : objectiveCounterTarget(objective);
    if (goal == null || disabledReason != null) return false;
    if (pending(objectiveCountRegister(objectiveId))) return false;
    final next = _recordedCount(objectiveId) + delta;
    return delta != 0 && next >= 0 && next <= goal;
  }

  /// The quest checklist of the effective mode's started tasks.
  ///
  /// [markerTaskIds] and [markerObjectiveIds] are the task and objective IDs
  /// carried by the current map's quest markers.
  QuestChecklist questChecklist({
    Set<String> markerTaskIds = const {},
    Set<String> markerObjectiveIds = const {},
  }) => buildQuestChecklist(
    catalog: progressCatalog,
    winners: _winners,
    markerTaskIds: markerTaskIds,
    markerObjectiveIds: markerObjectiveIds,
  );

  /// The filter for quest markers, or `null` to leave every marker eligible.
  ///
  /// It is `null` while progress is not loaded, is unavailable or unreadable,
  /// or when no task is started.
  QuestMarkerFilter? get questMarkerFilter {
    if (disabledReason != null || _scope == null) return null;
    return buildQuestMarkerFilter(catalog: progressCatalog, winners: _winners);
  }

  /// Records an objective as done or, for a non-counter, as not done.
  ///
  /// A counter objective records its target count when [complete] is `true`
  /// and cannot be unticked; the request is then ignored. The entry is also
  /// ignored while the objective's previous entry is still being read back.
  Future<void> setObjectiveComplete(String objectiveId, bool complete) async {
    final objective = _objective(objectiveId);
    if (objective == null) {
      _invalid(
        objectiveCompleteRegister(objectiveId),
        'Quest data is not loaded for this objective.',
      );
      return;
    }
    final goal = objectiveCounterTarget(objective);
    if (goal == null) {
      await _append(
        objectiveCompleteRegister(objectiveId),
        ProgressBoolean(complete),
      );
    } else if (complete) {
      await _append(objectiveCountRegister(objectiveId), ProgressInteger(goal));
    }
  }

  /// Moves a counter objective's count by [delta], within 0 and its target.
  ///
  /// The step is computed from the count last read, and is ignored while the
  /// previous entry for the objective is still being read back, so each click
  /// records exactly one new absolute count.
  Future<void> stepObjectiveCount(String objectiveId, int delta) async {
    if (!canStepObjective(objectiveId, delta)) return;
    await _append(
      objectiveCountRegister(objectiveId),
      ProgressInteger(_recordedCount(objectiveId) + delta),
    );
  }

  /// Records a counter objective's absolute [count], from 0 to its target.
  ///
  /// A count outside that range, or for an objective that is not a counter,
  /// is rejected with a reason on the objective's count register.
  Future<void> setObjectiveCount(String objectiveId, int count) async {
    final target = objectiveCountRegister(objectiveId);
    final objective = _objective(objectiveId);
    final goal = objective == null ? null : objectiveCounterTarget(objective);
    if (goal == null || count < 0 || count > goal) {
      _invalid(target, 'Count must be from 0 to its target.');
      return;
    }
    await _append(target, ProgressInteger(count));
  }

  TaskObjective? _objective(String objectiveId) {
    final catalog = progressCatalog;
    if (catalog == null) return null;
    if (!identical(catalog, _indexedCatalog)) {
      final index = <String, TaskObjective>{};
      for (final task in catalog.tasks) {
        for (final objective in task.objectives) {
          index.putIfAbsent(objective.id, () => objective);
        }
      }
      _indexedCatalog = catalog;
      _objectiveIndex = index;
    }
    return _objectiveIndex[objectiveId];
  }

  int _recordedCount(String objectiveId) =>
      switch (_winners[objectiveCountRegister(objectiveId)]?.value) {
        ProgressInteger(:final value) => value,
        _ => 0,
      };

  /// Sets a listed task's state, or clears it when [state] is `null`.
  ///
  /// A fenced edit applies only to the mode and wipe the player saw. For an
  /// explicit retry, [retry] permits submission before the projection is read.
  Future<ProgressWriteOutcome> setTaskState(
    String taskId,
    ProgressTaskStatus? state, {
    ProgressWriteFence? fence,
    bool retry = false,
  }) async {
    if (fence != null && !_admitsFence(fence, retry: retry)) {
      return const ProgressWriteDropped();
    }
    final target = ProgressTarget(
      kind: ProgressEntityKind.task,
      id: taskId,
      field: ProgressField.state,
    );
    if (progressCatalog?.tasksById.containsKey(taskId) != true) {
      if (fence == null) {
        _invalid(target, 'Task data is not loaded for this task.');
      }
      return const ProgressWriteDropped();
    }
    return _append(
      target,
      state == null ? const ProgressUnset() : ProgressTaskState(state),
      fence: fence,
    );
  }

  /// Clears a known value to explicit unknown.
  Future<void> clear(ProgressTarget target) async {
    if (!canClear(target)) return;
    await _append(target, const ProgressUnset());
  }

  /// Undoes or redoes the currently shown manual winner.
  ///
  /// With [shown], acts only on the same displayed manual event and action.
  Future<ProgressWriteOutcome> undoOrRedo(
    ProgressTarget target, {
    ShownChange? shown,
  }) async {
    final fence = shown?.fence;
    if (fence != null && !_admitsFence(fence)) {
      return const ProgressWriteDropped();
    }
    final event = _winners[target];
    if (event == null || event.source != ProgressSource.manual) {
      return const ProgressWriteDropped();
    }
    final undo = event.undoOf == null;
    if (shown != null &&
        (shown.eventId != event.eventId || shown.undo != undo)) {
      return const ProgressWriteDropped();
    }
    final questUndo =
        target.kind == ProgressEntityKind.task &&
            target.field == ProgressField.state
        ? (
            target: target,
            shownAlias: shown == null
                ? questAliasForTarget(target)
                : shown.questAlias,
          )
        : null;
    return _perform(
      target,
      (mode) => undo
          ? _access.undo(
              mode,
              event.scope.cycleId,
              event.eventId,
              fence: fence,
              questUndo: questUndo,
            )
          : _access.redo(
              mode,
              event.scope.cycleId,
              event.eventId,
              fence: fence,
              questUndo: questUndo,
            ),
      fence: fence,
      refreshOnConflict: true,
    );
  }

  /// Finds up to 50 task names containing the trimmed query, ignoring case.
  List<CatalogTask> searchTasks(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    final results = <CatalogTask>[];
    for (final task in progressCatalog?.tasks ?? const <CatalogTask>[]) {
      if (task.name.toLowerCase().contains(needle)) {
        results.add(task);
        if (results.length == 50) break;
      }
    }
    return List.unmodifiable(results);
  }

  /// Whether the search has more matching tasks than the display limit.
  bool searchTruncated(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return false;
    var matches = 0;
    for (final task in progressCatalog?.tasks ?? const <CatalogTask>[]) {
      if (task.name.toLowerCase().contains(needle) && ++matches > 50) {
        return true;
      }
    }
    return false;
  }

  void _invalid(ProgressTarget target, String message) {
    if (_disposed || disabledReason != null || pending(target)) return;
    _failures[(_mode, target)] = _RowFailure(message);
    notifyListeners();
  }

  bool _admitsFence(ProgressWriteFence fence, {bool retry = false}) =>
      fence.mode == _mode &&
      fence.modeIsEffective() &&
      fence.cycleId == activeCycleId &&
      (retry || projectionCurrent);

  Future<ProgressWriteOutcome> _append(
    ProgressTarget target,
    ProgressValue value, {
    ProgressWriteFence? fence,
  }) => _perform(
    target,
    (mode) => _access.appendManual(mode, target, value, fence: fence),
    fence: fence,
  );

  Future<ProgressWriteOutcome> _perform(
    ProgressTarget target,
    Future<ProgressResult<ProgressEvent>> Function(GameMode) action, {
    ProgressWriteFence? fence,
    bool refreshOnConflict = false,
  }) async {
    final submittingMode = _mode;
    final key = (submittingMode, target);
    if (_disposed || disabledReason != null || !_pending.add(key)) {
      return const ProgressWriteDropped();
    }
    final submitted = fence?.scope ?? writeScope;
    _failures.remove(key);
    notifyListeners();
    final result = await action(submittingMode);
    final ProgressWriteOutcome outcome;
    switch (result) {
      case ProgressSuccess<ProgressEvent>(:final value):
        outcome = ProgressWritten(value.scope);
        if (_disposed) return outcome;
        // Absolute edits must not be repeated against an old displayed value.
        if ((target.kind == ProgressEntityKind.objective ||
                target == playerLightkeeperAccessTarget) &&
            _mode == submittingMode &&
            _attachments > 0) {
          _held[key] = _readsStarted + 1;
        }
        if (_mode == submittingMode) _requestRead();
      case ProgressFailure<ProgressEvent>(failure: ProgressScopeChanged()):
        outcome = const ProgressWriteDropped();
      case ProgressFailure<ProgressEvent>(:final failure, :final createdScope):
        final operationScope = createdScope == null
            ? submitted
            : (
                mode: submitted.mode,
                cycleId: createdScope.cycleId,
                modeEpoch: submitted.modeEpoch,
              );
        final conflict = failure is ProgressUndoConflict;
        final message = _failureMessage(failure);
        outcome = ProgressWriteFailed(
          message,
          operationScope,
          conflict ? FailureKind.conflict : FailureKind.storage,
        );
        if (_disposed) return outcome;
        if (fence == null || operationScope == writeScope) {
          final rowFailure = _RowFailure(message);
          if (refreshOnConflict && conflict && _mode == submittingMode) {
            // Preserve the conflict through the refresh that it triggers.
            rowFailure.preserveForRefresh = _reading;
            _requestRead();
          }
          _failures[key] = rowFailure;
        }
    }
    if (!_held.containsKey(key)) _pending.remove(key);
    if (!_disposed) notifyListeners();
    return outcome;
  }

  void _releaseHeld([int? readSequence]) {
    _held.removeWhere((key, after) {
      final release = readSequence == null || after <= readSequence;
      if (release) _pending.remove(key);
      return release;
    });
  }

  void _onAccess() {
    final revision = _access.progressRevision;
    final loaded = _access.loaded;
    final loadError = _access.loadError;
    final unavailable = _access.unavailableModes.contains(_mode);
    final changed =
        revision != _revision ||
        loaded != _loaded ||
        loadError != _loadError ||
        unavailable != _unavailable;
    if (!changed) return;
    if ((!loaded && _loaded) || (unavailable && !_unavailable)) {
      _generation++;
    }
    final shouldRead =
        revision != _revision ||
        loaded != _loaded ||
        unavailable != _unavailable;
    _revision = revision;
    _loaded = loaded;
    _loadError = loadError;
    _unavailable = unavailable;
    if (shouldRead) _requestRead();
    if (!_disposed) notifyListeners();
  }

  void _onCatalog() {
    final mode = _catalog.mode;
    final snapshot = _catalog.snapshot;
    if (mode == _catalogMode && identical(snapshot, _catalogSnapshot)) return;
    _catalogMode = mode;
    _catalogSnapshot = snapshot;
    _winners = _activeQuestAliases.project(_rawWinners);
    _requestRead();
    if (!_disposed) notifyListeners();
  }

  void _onMode() {
    final next = _effectiveMode();
    if (next == _mode) return;
    _mode = next;
    _modeEpoch++;
    _unavailable = _access.unavailableModes.contains(next);
    _generation++;
    _scope = null;
    _rawWinners = const {};
    _winners = const {};
    _readError = null;
    _loading = false;
    _requestRead();
    if (!_disposed) notifyListeners();
  }

  void _requestRead() {
    if (_disposed || _attachments == 0) return;
    if (_mode == GameMode.unknown ||
        !_access.loaded ||
        _access.unavailableModes.contains(_mode)) {
      _dirty = false;
      _loading = false;
      _releaseHeld();
      return;
    }
    if (_reading) {
      _dirty = true;
      return;
    }
    _reading = true;
    _dirty = false;
    _loading = true;
    final sequence = ++_readsStarted;
    final readMode = _mode;
    final generation = _generation;
    final oldFailures = <(GameMode, ProgressTarget), _RowFailure>{
      for (final entry in _failures.entries)
        if (entry.key.$1 == readMode) entry.key: entry.value,
    };
    unawaited(_read(readMode, generation, sequence, oldFailures));
  }

  Future<void> _read(
    GameMode readMode,
    int generation,
    int sequence,
    Map<(GameMode, ProgressTarget), _RowFailure> oldFailures,
  ) async {
    final result = await _access.readCurrent(readMode);
    _reading = false;
    if (_disposed) return;
    final heldBefore = _held.length;
    final current =
        _attachments > 0 && generation == _generation && readMode == _mode;
    if (current) {
      switch (result) {
        case ProgressSuccess<LocalProgressSnapshot>(:final value):
          _scope = value.scope;
          _rawWinners = value.winners;
          _winners = _activeQuestAliases.project(_rawWinners);
          _projectedGeneration = generation;
          _readError = null;
          for (final entry in oldFailures.entries) {
            if (identical(_failures[entry.key], entry.value)) {
              if (entry.value.preserveForRefresh) {
                entry.value.preserveForRefresh = false;
              } else {
                _failures.remove(entry.key);
              }
            }
          }
        case ProgressFailure<LocalProgressSnapshot>(:final failure):
          _readError =
              'Progress could not be read: ${_failureMessage(failure)}';
      }
      _loading = false;
    }
    _releaseHeld(sequence);
    if (_dirty) _requestRead();
    if (current || _held.length != heldBefore) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _access.removeListener(_onAccess);
    _catalog.removeListener(_onCatalog);
    _modeChanges.removeListener(_onMode);
    super.dispose();
  }
}

class _RowFailure {
  _RowFailure(this.message);
  final String message;
  bool preserveForRefresh = false;
}
