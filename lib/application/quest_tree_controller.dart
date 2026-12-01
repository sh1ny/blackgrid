import 'dart:collection';

import 'package:targrid_progress/targrid_progress.dart';
import 'package:flutter/foundation.dart';

import '../domain/catalog.dart';
import '../domain/local_progress.dart';
import '../ui/quests/quest_tree_layout.dart';
import 'catalog_controller.dart';
import 'local_progress_access.dart';
import 'manual_progress_controller.dart';

/// Whether the Quests area has a graph to display.
sealed class QuestAreaState {
  const QuestAreaState._();
}

/// No effective game mode has been chosen.
final class QuestNoMode extends QuestAreaState {
  const QuestNoMode() : super._();
}

/// The effective mode is waiting for its first catalog.
final class QuestLoading extends QuestAreaState {
  const QuestLoading() : super._();
}

/// No tasks are present in the effective mode's catalog.
final class QuestNoData extends QuestAreaState {
  const QuestNoData() : super._();
}

/// The prerequisites in this catalog cannot be drawn.
final class QuestInvalid extends QuestAreaState {
  /// Creates an error with a player-readable cause.
  const QuestInvalid(this.cause) : super._();

  /// The first reason the graph cannot be built.
  final String cause;
}

/// The effective mode has a usable graph.
final class QuestReady extends QuestAreaState {
  const QuestReady() : super._();
}

/// A trader chip, or the Other chip when its ID is null.
typedef QuestTrader = ({String? id, String name, int questCount});

/// Up to eight matches of each kind and the two independent truncation flags.
typedef QuestSearchResults = ({
  List<CatalogTask> quests,
  List<CatalogItem> items,
  bool moreQuests,
  bool moreItems,
});

/// When an item grant is received.
enum QuestRewardPhase {
  /// When the quest is accepted.
  start,

  /// When the quest is handed in.
  finish,
}

/// One known grant of the filtered item, with a possibly unknown quantity.
typedef QuestRewardGrant = ({QuestRewardPhase phase, int? quantity});

/// All grants that make a quest count as one reward match.
final class QuestRewardMatch {
  QuestRewardMatch._(this.quest, this.grants, int? total)
    : badge = total == null ? '×?' : '×$total';

  /// The quest granting the filtered item.
  final CatalogTask quest;

  /// The matching grant rows, start first, retaining unknown quantities.
  final List<QuestRewardGrant> grants;

  /// The summed quantity, or `×?` if any row is unknown.
  final String badge;

  /// Describes each grant separately for the filter badge's accessible label.
  String accessibleLabel(String item) {
    final entries = grants.map((grant) {
      final quantity = grant.quantity?.toString() ?? 'amount unknown';
      return '$quantity on ${grant.phase.name}';
    });
    return 'Rewards $item: ${entries.join(', ')}';
  }
}

/// A one-time request to reveal a quest after the pane lays out.
final class QuestScrollRequest {
  QuestScrollRequest._(this.questId, {this.firstReward = false});

  /// The quest to reveal, or null for the first local reward match.
  final String? questId;

  /// Whether geometry should choose the first local reward match.
  final bool firstReward;
}

/// The exact operation that can be repeated after a Mark or Clear failure.
final class QuestRetry {
  QuestRetry._(this.questId, this.state, this.scope);

  /// The register that could not be changed.
  final String questId;

  /// The value to try again, or null for Clear.
  final ProgressTaskStatus? state;

  /// The failed operation's mode, wipe and epoch, never the active one.
  final WriteScope scope;
}

/// A failure message for the action's toast, with Retry only for Mark or Clear.
final class QuestEditNotice {
  QuestEditNotice._(this.message, [this.retry]);

  /// The failure text with the action and quest name.
  final String message;

  /// The original operation if it can be retried.
  final QuestRetry? retry;
}

/// Owns the Quests area's graph and the view shared with its inspector.
///
/// Trader, selection, focus and reward filter are kept per mode for this
/// session and are never persisted. Writes go only through
/// [ManualProgressController].
final class QuestTreeController extends ChangeNotifier {
  /// Observes the effective catalog and recorded progress.
  QuestTreeController({
    required CatalogController catalog,
    required this.progress,
  }) : _catalog = catalog {
    progress.addListener(_progressChanged);
    catalog.addListener(_catalogChanged);
    _sync();
  }

  final CatalogController _catalog;

  /// The single authority for displayed progress and quest state edits.
  final ManualProgressController progress;

  final _sessions = <GameMode, _QuestSession>{};
  final _failed = <(WriteScope, String), String>{};
  CatalogSnapshot? _snapshot;
  CatalogStatus? _status;
  ProgressCatalog? _source;
  QuestGraph? _graph;
  QuestRewardIndex? _rewards;
  Set<String> _rewardItemIds = const {};
  Map<String?, QuestViewInput> _views = const {};
  Map<String?, QuestTrader> _chips = const {};
  List<QuestTrader> _traders = const [];
  late WriteScope _writeScope;
  var _mode = GameMode.unknown;
  var _projectionCurrent = false;
  var _disposed = false;
  QuestAreaState _areaState = const QuestNoMode();
  String? _graphError;
  QuestUnlockPath? _path;
  Set<String> _pathIds = const {};
  Map<String, QuestRewardMatch> _matches = const {};
  Map<String?, List<QuestRewardMatch>> _matchesByTrader = const {};
  QuestScrollRequest? _scrollRequest;

  /// The effective game mode in the area.
  GameMode get mode => _mode;

  /// Whether a catalog read is in flight for the area.
  bool get catalogLoading => _status == CatalogStatus.loading;

  /// Why the graph is unavailable, or ready if it can be drawn.
  QuestAreaState get areaState => _areaState;

  /// The identity of the current task catalog, used to retire open menus.
  ProgressCatalog? get catalogIdentity => _source;

  /// The active mode and wipe for a new progress write.
  WriteScope get writeScope => _writeScope;

  /// Whether recorded values are safe to display for the shown wipe.
  bool get projectionCurrent => _projectionCurrent;

  _QuestSession? get _session =>
      _areaState is QuestReady ? _sessions[_mode] : null;

  /// Chips in catalog order, with Other last when needed.
  List<QuestTrader> get traders => _traders;

  /// The chip whose quests are shown.
  QuestTrader? get currentTrader => _session?.trader;

  /// The current trader's normalized graph input.
  QuestViewInput? get view =>
      currentTrader == null ? null : _views[currentTrader!.id];

  /// The selected quest in the current view, if any.
  String? get selectedId => _session?.selected;

  /// The node with remembered keyboard focus, if any.
  String? get focusedId => _session?.focused;

  /// The full known path into the selected quest, across all traders.
  QuestUnlockPath? get unlockPath => _path;

  /// The reward item being filtered, if any.
  String? get rewardItemId => _session?.reward;

  /// All rewarding quests, keyed by quest ID.
  Map<String, QuestRewardMatch> get rewardMatches => _matches;

  /// The rewarding quests grouped in trader chip order.
  Map<String?, List<QuestRewardMatch>> get rewardMatchesByTrader =>
      _matchesByTrader;

  /// The latest scroll request, or null to keep the existing scroll offsets.
  QuestScrollRequest? get scrollRequest => _scrollRequest;

  /// Returns the catalog quest with [id], if the area is ready.
  CatalogTask? task(String id) =>
      _areaState is QuestReady ? _source?.tasksById[id] : null;

  /// Returns an item label, or the explicit label for missing item data.
  String itemName(String id) =>
      _snapshot?.items[id]?.name ?? 'Item not in item data';

  /// Returns the known trader, if the catalog lists the quest's owner.
  QuestTrader? owningTrader(CatalogTask quest) {
    final raw = quest.traderId;
    return raw == null ? null : _chips[raw];
  }

  /// Returns the graph rows immediately unlocked by [id].
  List<QuestDependency> directUnlocks(String id) =>
      _graph?.directUnlocks(id) ?? const [];

  /// Returns the number of local reward matches on a trader chip.
  int matchCount(String? traderId) => _matchesByTrader[traderId]?.length ?? 0;

  /// Whether the selection path includes this quest, including its endpoint.
  bool onPath(String id) => _pathIds.contains(id);

  /// Whether the node should recede under the path or reward filter.
  bool nodeDimmed(String id) => selectedId != null
      ? !_pathIds.contains(id)
      : rewardItemId != null && !_matches.containsKey(id);

  /// Whether the edge should recede under the path or reward filter.
  bool edgeDimmed(QuestViewEdge edge) =>
      nodeDimmed(edge.from) || nodeDimmed(edge.to);

  /// Opens a trader chip while keeping a selection still drawn there.
  void switchTrader(String? id) {
    final state = _session;
    final trader = _chips[id];
    if (state == null || trader == null || state.trader == trader) return;
    final next = _views[id]!;
    state.trader = trader;
    if (state.selected case final selected? when !next.contains(selected)) {
      state.selected = null;
    }
    state.focused = state.selected;
    _updatePath(state);
    _scrollRequest = switch ((state.reward, state.selected)) {
      (final String _, _) => _rewardScroll(id),
      (_, final String selected) => QuestScrollRequest._(selected),
      _ => null,
    };
    notifyListeners();
  }

  /// Selects a drawn quest, or clears selection while leaving focus in place.
  void selectQuest(String? id) {
    final state = _session;
    if (state == null || (id != null && view?.contains(id) != true)) return;
    if (id == state.selected && (id == null || id == state.focused)) return;
    state.selected = id;
    if (id != null) state.focused = id;
    _updatePath(state);
    notifyListeners();
  }

  /// Remembers a drawn node as the graph's keyboard focus.
  void focusQuest(String id) {
    final state = _session;
    if (state == null || id == state.focused || view?.contains(id) != true) {
      return;
    }
    state.focused = id;
    notifyListeners();
  }

  /// Jumps to a quest in its own trader view without clearing the filter.
  void openQuest(String id) => _jumpToQuest(id, clearFilter: false);

  /// Picks a quest search result, clearing any reward filter.
  void chooseQuest(String id) => _jumpToQuest(id, clearFilter: true);

  void _jumpToQuest(String id, {required bool clearFilter}) {
    final state = _session;
    final quest = task(id);
    if (state == null || quest == null) return;
    state.trader = owningTrader(quest) ?? _chips[null]!;
    state.selected = id;
    state.focused = id;
    if (clearFilter && state.reward != null) {
      state.reward = null;
      _updateMatches(state);
    }
    _updatePath(state);
    _scrollRequest = QuestScrollRequest._(id);
    notifyListeners();
  }

  /// Filters by a rewarded item, keeping any current quest selected.
  void chooseReward(String id) {
    final state = _session;
    if (state == null || !_rewardItemIds.contains(id)) return;
    if (state.reward != id) {
      state.reward = id;
      _updateMatches(state);
    }
    _scrollRequest = _rewardScroll(state.trader!.id);
    notifyListeners();
  }

  /// Clears only the reward filter, leaving selection and focus in place.
  void clearRewardFilter() {
    final state = _session;
    if (state == null || state.reward == null) return;
    state.reward = null;
    _updateMatches(state);
    _scrollRequest = null;
    notifyListeners();
  }

  /// Finds quests by name and rewarded items by name or short name.
  QuestSearchResults search(String query) {
    const limit = 8;
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty || _areaState is! QuestReady) {
      return const (quests: [], items: [], moreQuests: false, moreItems: false);
    }
    final matchingQuests = progress.searchTasks(needle);
    final matchingItems = <CatalogItem>[];
    final items = _snapshot?.items;
    var moreItems = false;
    if (items != null) {
      for (final id in _rewardItemIds) {
        final item = items[id];
        if (item == null ||
            (!item.name.toLowerCase().contains(needle) &&
                item.shortName?.toLowerCase().contains(needle) != true)) {
          continue;
        }
        if (matchingItems.length == limit) {
          moreItems = true;
          break;
        }
        matchingItems.add(item);
      }
    }
    return (
      quests: matchingQuests.length > limit
          ? List.unmodifiable(matchingQuests.take(limit))
          : matchingQuests,
      items: UnmodifiableListView(matchingItems),
      moreQuests: matchingQuests.length > limit,
      moreItems: moreItems,
    );
  }

  /// Reads a recorded state only from a current progress projection.
  ProgressTaskStatus? recordedState(String id) => _projectionCurrent
      ? switch (progress.value(_target(id))) {
          ProgressTaskState(value: final state) => state,
          _ => null,
        }
      : null;

  /// Returns the source label of a known state.
  String? sourceLabel(String id) =>
      _projectionCurrent ? progress.sourceLabel(_target(id)) : null;

  /// Whether a progress edit for this quest is still running.
  bool saving(String id) => progress.pending(_target(id));

  /// The last failed Quests Mark or Clear for this quest and active scope.
  String? saveFailure(String id) => _failed[(_writeScope, id)];

  /// Captures a displayed Undo or Redo, if there is a manual winner in scope.
  ShownChange? shownChange(String id, ProgressWriteFence fence) {
    if (!_projectionCurrent || fence.scope != _writeScope) return null;
    final event = progress.winners[_target(id)];
    if (event == null ||
        event.source != ProgressSource.manual ||
        event.scope.mode != fence.mode ||
        event.scope.cycleId != fence.cycleId) {
      return null;
    }
    return ShownChange(
      fence: fence,
      eventId: event.eventId,
      undo: event.undoOf == null,
      questAlias: progress.questAliasForTarget(_target(id)),
    );
  }

  /// Marks or clears a quest in the scope captured by its displayed control.
  Future<QuestEditNotice?> setState(
    String id,
    ProgressTaskStatus? state, {
    required ProgressWriteFence fence,
  }) => _setState(id, state, fence, retry: false);

  /// Repeats exactly the failed operation, not one against the current wipe.
  Future<QuestEditNotice?> retrySave(QuestRetry retry) => _setState(
    retry.questId,
    retry.state,
    progress.writeFence(retry.scope),
    retry: true,
  );

  Future<QuestEditNotice?> _setState(
    String id,
    ProgressTaskStatus? state,
    ProgressWriteFence fence, {
    required bool retry,
  }) async {
    final quest = task(id);
    if (quest == null) return null;
    final outcome = await progress.setTaskState(
      id,
      state,
      fence: fence,
      retry: retry,
    );
    if (_disposed) return null;
    switch (outcome) {
      case ProgressWritten(:final scope):
        _clearFailure(id, scope, fence.modeEpoch);
      case ProgressWriteFailed(:final message, :final scope):
        if (scope != _writeScope) return null;
        _failed[(scope, id)] = message;
        notifyListeners();
        return QuestEditNotice._(
          "Couldn't save ${quest.name}: $message",
          QuestRetry._(id, state, scope),
        );
      case ProgressWriteDropped():
        break;
    }
    return null;
  }

  /// Compensates or reapplies the exact manual record the control displayed.
  Future<QuestEditNotice?> undoOrRedo(String id, ShownChange shown) async {
    final quest = task(id);
    if (quest == null) return null;
    final outcome = await progress.undoOrRedo(_target(id), shown: shown);
    if (_disposed) return null;
    switch (outcome) {
      case ProgressWritten(:final scope):
        _clearFailure(id, scope, shown.fence.modeEpoch);
      case ProgressWriteFailed(:final message, :final scope):
        if (scope != _writeScope) return null;
        final action = shown.undo ? 'undo' : 'redo';
        return QuestEditNotice._("Couldn't $action ${quest.name}: $message");
      case ProgressWriteDropped():
        break;
    }
    return null;
  }

  void _clearFailure(String id, ProgressScope scope, int epoch) {
    final write = (mode: scope.mode, cycleId: scope.cycleId, modeEpoch: epoch);
    if (_failed.remove((write, id)) != null) notifyListeners();
  }

  static ProgressTarget _target(String id) => ProgressTarget(
    kind: ProgressEntityKind.task,
    id: id,
    field: ProgressField.state,
  );

  void _catalogChanged() {
    if (identical(_snapshot, _catalog.snapshot) && _status == _catalog.status) {
      return;
    }
    _sync();
  }

  void _progressChanged() => _sync();

  void _sync() {
    final mode = progress.mode;
    final source = progress.progressCatalog;
    final rebuild = mode != _mode || !identical(_source, source);
    _mode = mode;
    _snapshot = _catalog.snapshot;
    _status = _catalog.status;
    _projectionCurrent = progress.projectionCurrent;
    final scope = progress.writeScope;
    if (_failed.isNotEmpty && _writeScope != scope) _failed.clear();
    _writeScope = scope;
    if (rebuild) {
      _source = source;
      _rebuild(source);
    }
    _areaState = switch ((mode, source, _graphError, _status)) {
      (GameMode.unknown, _, _, _) => const QuestNoMode(),
      (_, null, _, CatalogStatus.loading) => const QuestLoading(),
      (_, _, final String error, _) => QuestInvalid(error),
      _ => _graph == null ? const QuestNoData() : const QuestReady(),
    };
    if (rebuild) {
      _scrollRequest = null;
      if (_areaState is QuestReady) {
        final state = _sessions.putIfAbsent(mode, _QuestSession.new);
        _prune(state);
        _updatePath(state);
        _updateMatches(state);
      } else {
        _path = null;
        _pathIds = const {};
        _matches = const {};
        _matchesByTrader = const {};
      }
    }
    notifyListeners();
  }

  void _rebuild(ProgressCatalog? source) {
    _graph = null;
    _graphError = null;
    _rewards = null;
    _rewardItemIds = const {};
    _chips = const {};
    _traders = const [];
    _views = const {};
    if (source == null || source.tasks.isEmpty) return;

    final QuestGraph graph;
    try {
      graph = QuestGraph(source);
    } on FormatException catch (error) {
      _graphError = switch (error.message) {
        final String reason when reason.startsWith('Duplicate quest ID:') =>
          'Two quests share one ID.',
        final String reason
            when reason.startsWith('Unresolved prerequisite ') =>
          "A quest needs a quest that isn't in this data.",
        _ => 'The prerequisite list loops back on itself.',
      };
      return;
    }
    _graph = graph;
    _rewards = QuestRewardIndex(source);
    final listed = {
      for (final trader in source.traders ?? const <CatalogTraderLevels>[])
        trader.id: trader,
    };
    final groups = <String?, Set<String?>>{};
    final counts = <String?, int>{};
    final order = <String, int>{};
    final items = <String>{};
    for (final (i, quest) in source.tasks.indexed) {
      final raw = quest.traderId;
      final key = listed.containsKey(raw) ? raw : null;
      (groups[key] ??= {}).add(raw);
      counts.update(key, (count) => count + 1, ifAbsent: () => 1);
      order[quest.id] = i;
      for (final grant
          in quest.startItemRewards ?? const <CatalogItemReward>[]) {
        items.add(grant.itemId);
      }
      for (final grant
          in quest.finishItemRewards ?? const <CatalogItemReward>[]) {
        items.add(grant.itemId);
      }
    }
    _rewardItemIds = items;
    _chips = {
      for (final trader in listed.values)
        if (counts[trader.id] case final count?)
          trader.id: (id: trader.id, name: trader.name, questCount: count),
      if (counts[null] case final count?)
        null: (id: null, name: 'Other', questCount: count),
    };
    _traders = List.unmodifiable(_chips.values);
    _views = {
      for (final MapEntry(:key, :value) in groups.entries)
        key: QuestViewInput.fromTraderGroups(
          value.map(graph.forTrader),
          catalogOrder: order,
        ),
    };
  }

  void _prune(_QuestSession state) {
    final previous = state.trader;
    state.trader =
        (previous == null ? null : _chips[previous.id]) ?? _traders.first;
    final view = _views[state.trader!.id]!;
    if (state.selected case final selected? when !view.contains(selected)) {
      state.selected = null;
    }
    if (state.focused case final focused? when !view.contains(focused)) {
      state.focused = null;
    }
    if (state.reward case final reward? when !_rewardItemIds.contains(reward)) {
      state.reward = null;
    }
  }

  void _updatePath(_QuestSession state) {
    if (state.selected case final id?) {
      _path = _graph!.unlockPath(id);
      _pathIds = {id, ..._path!.taskIds};
    } else {
      _path = null;
      _pathIds = const {};
    }
  }

  void _updateMatches(_QuestSession state) {
    final id = state.reward;
    if (id == null) {
      _matches = const {};
      _matchesByTrader = const {};
      return;
    }
    final matches = <String, QuestRewardMatch>{};
    final byTrader = <String?, List<QuestRewardMatch>>{};
    for (final quest in _rewards!.questsRewarding(id)) {
      final grants = <QuestRewardGrant>[];
      var sum = 0;
      var unknown = false;
      void add(List<CatalogItemReward>? rows, QuestRewardPhase phase) {
        if (rows == null) return;
        for (final row in rows) {
          if (row.itemId != id) continue;
          final quantity = row.quantity;
          grants.add((phase: phase, quantity: quantity));
          if (quantity == null) {
            unknown = true;
          } else {
            sum += quantity;
          }
        }
      }

      add(quest.startItemRewards, QuestRewardPhase.start);
      add(quest.finishItemRewards, QuestRewardPhase.finish);
      final match = QuestRewardMatch._(
        quest,
        UnmodifiableListView(grants),
        unknown ? null : sum,
      );
      matches[quest.id] = match;
      (byTrader[owningTrader(quest)?.id] ??= []).add(match);
    }
    _matches = UnmodifiableMapView(matches);
    _matchesByTrader = UnmodifiableMapView({
      for (final trader in _traders)
        if (byTrader[trader.id] case final matches?)
          trader.id: UnmodifiableListView(matches),
    });
  }

  QuestScrollRequest? _rewardScroll(String? trader) => matchCount(trader) == 0
      ? null
      : QuestScrollRequest._(null, firstReward: true);

  @override
  void dispose() {
    _disposed = true;
    progress.removeListener(_progressChanged);
    _catalog.removeListener(_catalogChanged);
    super.dispose();
  }
}

final class _QuestSession {
  QuestTrader? trader;
  String? selected;
  String? focused;
  String? reward;
}
