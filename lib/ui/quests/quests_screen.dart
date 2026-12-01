import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/quest_tree_controller.dart';
import '../ember/ember_tokens.dart';
import '../ember/theme_access.dart';
import '../labels.dart';
import 'quest_canvas.dart';
import 'quest_navigation.dart';
import 'quest_node_menu.dart';
import 'quest_progress_view.dart';
import 'quest_search.dart';
import 'quest_tree_layout.dart';
import 'quest_visuals.dart';

/// The Quests area's interactive tree and read-only Progress view.
class QuestsScreen extends StatefulWidget {
  /// Creates the area over the view shared with the inspector.
  const QuestsScreen({
    super.key,
    required this.controller,
    required this.onOpenItemData,
    required this.onShowDetails,
  });

  /// Supplies quests and progress, and stores the mode's view state.
  final QuestTreeController controller;

  /// Opens Settings at Item and map data.
  final VoidCallback onOpenItemData;

  /// Opens the inspector for the quest that should regain focus on close.
  final ValueChanged<String> onShowDetails;

  @override
  QuestsScreenState createState() => QuestsScreenState();
}

/// Owns the current view, graph geometry, scroll offsets and keyboard focus.
class QuestsScreenState extends State<QuestsScreen> {
  final _viewport = GlobalKey();
  final _menu = GlobalKey<QuestNodeMenuState>();
  final _graphFocus = FocusNode(debugLabel: 'Quest graph');
  final _searchFocus = FocusNode(debugLabel: 'Quest search');
  final _horizontal = ScrollController();
  final _vertical = ScrollController();
  QuestViewInput? _view;
  QuestChainLayout? _chain;
  QuestStandaloneLayout? _grid;
  QuestEdgePaths? _edgePaths;
  QuestNavigation? _navigation;
  TextScaler? _scaler;
  (List<String>, Size, double, double)? _gridKey;
  Size _nodeSize = const Size(188, 44);
  QuestScrollRequest? _handledScroll;
  bool _scrollScheduled = false;
  bool _showingProgress = false;

  QuestTreeController get _q => widget.controller;

  /// Opens Tree and focuses its search field when search is available.
  void focusSearch() {
    if (_showTree()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_showingProgress) _focusTreeSearch();
      });
    } else {
      _focusTreeSearch();
    }
  }

  void _focusTreeSearch() {
    if (_q.areaState is QuestReady) _searchFocus.requestFocus();
  }

  /// Opens Tree and reveals a quest requested by the inspector.
  void openQuest(String id) {
    _showTree();
    _q.openQuest(id);
  }

  bool _showTree() {
    if (!_showingProgress) return false;
    setState(() => _showingProgress = false);
    return true;
  }

  /// Restores the requested node, falling back to the first drawn one.
  ///
  /// Returns false if the shell should focus the inspector toggle instead.
  bool restoreQuestFocus(String id) {
    if (_showingProgress || _q.view == null || _navigation == null) {
      return false;
    }
    final target = _q.view!.contains(id) ? id : _navigation!.first;
    if (target == null) return false;
    _q.focusQuest(target);
    _graphFocus.requestFocus();
    _reveal(target);
    return true;
  }

  @override
  void initState() {
    super.initState();
    _attach(_q);
  }

  void _attach(QuestTreeController q) {
    q.addListener(_changed);
    q.progress.attach();
  }

  void _detach(QuestTreeController q) {
    q.removeListener(_changed);
    q.progress.detach();
  }

  @override
  void didUpdateWidget(covariant QuestsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != _q) {
      _detach(oldWidget.controller);
      _attach(_q);
      _discardGraph();
    }
  }

  @override
  void dispose() {
    _detach(_q);
    _graphFocus.dispose();
    _searchFocus.dispose();
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  void _changed() {
    if (!identical(_view, _q.view)) _discardGraph();
    setState(() {});
  }

  void _discardGraph() {
    _view = null;
    _chain = null;
    _grid = null;
    _edgePaths = null;
    _navigation = null;
    _gridKey = null;
  }

  void _measureNode(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler == _scaler) return;
    _scaler = scaler;
    final text = TextPainter(
      text: TextSpan(text: 'Ag\nAg', style: questNodeLabelStyle),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    _nodeSize = Size(188, math.max(44.0, text.height + 16));
    text.dispose();
    _view = null;
  }

  void _layout(QuestViewInput view, double paneWidth) {
    final changed = !identical(_view, view);
    if (changed) {
      _view = view;
      _chain = layoutTraderQuests(view, node: _nodeSize);
      _edgePaths = QuestEdgePaths(_chain!.edges);
    }
    final chain = _chain!;
    final gridKey = (chain.gridIds, _nodeSize, paneWidth, chain.gridTop);
    final gridChanged = _gridKey != gridKey;
    if (gridChanged) {
      _gridKey = gridKey;
      final grid = layoutStandaloneGrid(
        chain.gridIds,
        node: _nodeSize,
        paneWidth: paneWidth,
        top: chain.gridTop,
      );
      _grid = grid;
    }
    if (changed || gridChanged) {
      _navigation = QuestNavigation({
        ...chain.nodes,
        ..._grid!.nodes,
      }, view.edges);
      _scheduleScroll();
    }
    if (!identical(_handledScroll, _q.scrollRequest)) _scheduleScroll();
  }

  void _scheduleScroll() {
    if (_scrollScheduled) return;
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      if (!mounted || _navigation == null) return;
      _clamp(_horizontal);
      _clamp(_vertical);
      final request = _q.scrollRequest;
      if (identical(request, _handledScroll)) return;
      _handledScroll = request;
      if (request == null) return;
      if (request.firstReward) {
        final view = _q.view!;
        final target = _navigation!.firstVisual(
          (id) => !view.isExternal(id) && _q.rewardMatches.containsKey(id),
        );
        if (target != null) _reveal(target);
      } else if (request.questId case final id?) {
        _reveal(id);
      }
    });
  }

  void _clamp(ScrollController controller) {
    if (!controller.hasClients) return;
    _jump(controller, controller.offset);
  }

  void _jump(ScrollController controller, double offset) {
    final position = controller.position;
    if (!position.hasContentDimensions) return;
    final next = offset.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (next != position.pixels) controller.jumpTo(next);
  }

  void _reveal(String id) {
    final rect = _nodeRect(id);
    if (rect == null) return;
    _revealAxis(_horizontal, rect.left, rect.right);
    _revealAxis(_vertical, rect.top, rect.bottom);
  }

  void _revealAxis(ScrollController controller, double start, double end) {
    if (!controller.hasClients) return;
    const margin = 24.0;
    final position = controller.position;
    final visible = position.viewportDimension;
    final offset = position.pixels;
    if (start - margin < offset) {
      _jump(controller, start - margin);
    } else if (end + margin > offset + visible) {
      _jump(controller, math.min(start, end + margin - visible));
    }
  }

  Rect? _nodeRect(String id) => _chain?.nodes[id] ?? _grid?.nodes[id];

  void _focusChanged(bool focused) {
    setState(() {});
    final id = _navigation?.first;
    if (focused && _q.focusedId == null && id != null) {
      _q.focusQuest(id);
      _reveal(id);
    }
  }

  void _pick(String id) {
    _q.selectQuest(id);
    _graphFocus.requestFocus();
  }

  void _details(String id) {
    _pick(id);
    widget.onShowDetails(id);
  }

  void _openMenu(String id, Offset globalPosition) {
    final render = _viewport.currentContext?.findRenderObject() as RenderBox?;
    if (render == null) return;
    _pick(id);
    _menu.currentState?.open(id, render.globalToLocal(globalPosition));
  }

  KeyEventResult _graphKey(FocusNode node, KeyEvent event) {
    if ((event is! KeyDownEvent && event is! KeyRepeatEvent) ||
        _menu.currentState?.isOpen == true) {
      return KeyEventResult.ignored;
    }
    final navigation = _navigation;
    final current = _q.focusedId ?? navigation?.first;
    if (current == null || navigation == null) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (_q.selectedId == null) return KeyEventResult.ignored;
      _q.selectQuest(null);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      _pick(current);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.contextMenu ||
        (key == LogicalKeyboardKey.f10 &&
            HardwareKeyboard.instance.isShiftPressed)) {
      final rect = _nodeRect(current)!;
      final render = _viewport.currentContext?.findRenderObject() as RenderBox?;
      if (render != null) {
        _reveal(current);
        _openMenu(
          current,
          render.localToGlobal(
            Offset(
              rect.left - _horizontal.offset,
              rect.bottom - _vertical.offset,
            ),
          ),
        );
      }
      return KeyEventResult.handled;
    }
    final move = switch (key) {
      LogicalKeyboardKey.arrowDown => QuestMove.down,
      LogicalKeyboardKey.arrowUp => QuestMove.up,
      LogicalKeyboardKey.arrowLeft => QuestMove.left,
      LogicalKeyboardKey.arrowRight => QuestMove.right,
      LogicalKeyboardKey.home => QuestMove.home,
      LogicalKeyboardKey.end => QuestMove.end,
      _ => null,
    };
    if (move == null) return KeyEventResult.ignored;
    if (navigation.move(current, move) case final next?) {
      _q.focusQuest(next);
      _reveal(next);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              label: Text('Tree', key: ValueKey('quest-view-tree')),
            ),
            ButtonSegment(
              value: true,
              label: Text('Progress', key: ValueKey('quest-view-progress')),
            ),
          ],
          selected: {_showingProgress},
          showSelectedIcon: false,
          onSelectionChanged: (selected) =>
              setState(() => _showingProgress = selected.single),
        ),
      ),
      const SizedBox(height: EmberSpace.sm),
      Expanded(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Offstage(
              offstage: _showingProgress,
              child: ExcludeFocus(
                excluding: _showingProgress,
                child: _tree(context),
              ),
            ),
            if (_showingProgress)
              _QuestPane(
                child: QuestProgressView(
                  key: const ValueKey('quest-progress'),
                  controller: _q,
                  onOpenItemData: widget.onOpenItemData,
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _tree(BuildContext context) {
    final q = _q;
    final area = q.areaState;
    _measureNode(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final search = SizedBox(
              width: math.min(280.0, constraints.maxWidth),
              child: QuestSearch(
                controller: q,
                focusNode: _searchFocus,
                enabled: area is QuestReady,
              ),
            );
            final chips = _TraderChips(controller: q);
            return MediaQuery.sizeOf(context).width <= 960 ||
                    constraints.maxWidth < 610
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (q.traders.isNotEmpty) ...[
                        chips,
                        const SizedBox(height: 8),
                      ],
                      search,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: chips),
                      const SizedBox(width: 12),
                      search,
                    ],
                  );
          },
        ),
        if (q.rewardItemId case final item?) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: _RewardChip(
              name: q.itemName(item),
              clear: q.clearRewardFilter,
            ),
          ),
        ],
        const SizedBox(height: 10),
        if ((area is QuestReady ? q.progress.progressUnavailableReason : null)
            case final reason?) ...[
          _QuestBanner(
            title: "Progress can't be read for ${modeLabel(q.mode)}",
            message: reason,
          ),
          const SizedBox(height: 10),
        ],
        Expanded(
          child: _QuestPane(
            child: switch (area) {
              QuestReady() => _ready(q.view!, q.currentTrader!),
              QuestNoMode() => const Center(child: Text('Choose a game mode')),
              QuestLoading() => const Center(child: Text('Loading quest data')),
              QuestNoData() => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'No quest data for ${modeLabel(q.mode)} yet',
                      style: EmberType.title,
                    ),
                    OutlinedButton(
                      onPressed: widget.onOpenItemData,
                      child: const Text('Open item data in Settings'),
                    ),
                  ],
                ),
              ),
              QuestInvalid(:final cause) => Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: _QuestBanner(
                    title: "Quest prerequisites in this data can't be drawn",
                    message:
                        '$cause Prices, item advice and quest progress are not affected. Refreshing item data may fix it.',
                    action: widget.onOpenItemData,
                  ),
                ),
              ),
            },
          ),
        ),
      ],
    );
  }

  Widget _ready(QuestViewInput view, QuestTrader trader) => LayoutBuilder(
    builder: (context, constraints) {
      final q = _q;
      final colors = context.ember;
      final name = trader.name;
      if (view.localIds.isEmpty) {
        return Center(
          child: Text('No quests from $name in ${modeLabel(q.mode)}'),
        );
      }
      _layout(view, constraints.maxWidth);
      final chain = _chain!;
      final grid = _grid!;
      final meta = EmberType.label.copyWith(color: colors.inkTertiary);
      final local = view.localIds.length;
      final external = view.externalIds.length;
      final item = q.rewardItemId;
      final counts = item != null && q.matchCount(trader.id) == 0
          ? 'No quests from $name reward ${q.itemName(item)}'
          : chain.linksOmitted
          ? '$local quests · $external from other traders · links not drawn'
          : '$local quests · ${chain.chainQuestCount} in chains · ${chain.gridIds.length} standalone'
                '${external == 0 ? '' : ' · $external from other traders'}';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(name, style: EmberType.title),
                Text(counts, style: meta),
                const _Legend(),
              ],
            ),
          ),
          if (chain.linksOmitted)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Text(
                'Too many links to draw for $name. The unlock path is in the inspector.',
                style: meta,
              ),
            ),
          const Divider(),
          Expanded(
            child: LayoutBuilder(
              builder: (context, viewport) {
                final width = math.max(
                  viewport.maxWidth,
                  math.max(chain.size.width, grid.size.width),
                );
                final height = math.max(
                  viewport.maxHeight,
                  math.max(chain.size.height, grid.size.height),
                );
                return ColoredBox(
                  key: _viewport,
                  color: colors.canvas,
                  child: QuestNodeMenu(
                    key: _menu,
                    controller: q,
                    graphFocus: _graphFocus,
                    onShowDetails: widget.onShowDetails,
                    child: Focus(
                      key: const ValueKey('quest-graph-focus'),
                      focusNode: _graphFocus,
                      onFocusChange: _focusChanged,
                      onKeyEvent: _graphKey,
                      child: Semantics(
                        label: '$name quest graph',
                        child: ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context)
                              .copyWith(scrollbars: false),
                          child: Scrollbar(
                            controller: _horizontal,
                            scrollbarOrientation: ScrollbarOrientation.bottom,
                            thumbVisibility: width > viewport.maxWidth,
                            notificationPredicate: (notice) =>
                                notice.metrics.axis == Axis.horizontal,
                            child: Scrollbar(
                              controller: _vertical,
                              notificationPredicate: (notice) =>
                                  notice.metrics.axis == Axis.vertical,
                              child: SingleChildScrollView(
                                key: const ValueKey('quest-viewport'),
                                controller: _vertical,
                                child: SingleChildScrollView(
                                  controller: _horizontal,
                                  scrollDirection: Axis.horizontal,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => q.selectQuest(null),
                                    child: SizedBox(
                                      width: width,
                                      height: height,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Positioned.fill(
                                            child: IgnorePointer(
                                              child: CustomPaint(
                                                painter: QuestGraphEdges(
                                                  _edgePaths!,
                                                  q,
                                                  colors,
                                                ),
                                              ),
                                            ),
                                          ),
                                          if (chain.band case final band?)
                                            _band(
                                              band,
                                              'Chains · ${chain.chainQuestCount} quests',
                                              meta,
                                              'chains',
                                            ),
                                          if (grid.band case final band?)
                                            _band(
                                              band,
                                              chain.linksOmitted
                                                  ? 'All quests · ${chain.gridIds.length} (links not drawn)'
                                                  : 'Standalone · ${chain.gridIds.length} quests (no prerequisite and nothing they unlock for this trader)',
                                              meta,
                                              'grid',
                                            ),
                                          for (final MapEntry(
                                                key: id,
                                                value: rect,
                                              )
                                              in chain.nodes.entries)
                                            _node(id, rect, view, item),
                                          for (final MapEntry(
                                                key: id,
                                                value: rect,
                                              )
                                              in grid.nodes.entries)
                                            _node(id, rect, view, item),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      );
    },
  );

  Widget _band(Rect band, String label, TextStyle style, String kind) =>
      Positioned(
        key: ValueKey('quest-band-$kind'),
        top: band.top,
        left: band.left,
        right: 16,
        height: band.height,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );

  Widget _node(String id, Rect rect, QuestViewInput view, String? item) {
    final q = _q;
    final task = q.task(id)!;
    final match = q.rewardMatches[id];
    return Positioned.fromRect(
      rect: rect,
      key: ValueKey(id),
      child: QuestCanvasNode(
        key: ValueKey('quest-node-$id'),
        name: task.name,
        trader: view.isExternal(id)
            ? q.owningTrader(task)?.name ?? 'Other trader'
            : null,
        state: q.recordedState(id),
        selected: q.selectedId == id,
        onPath: q.onPath(id),
        focused: _graphFocus.hasPrimaryFocus && q.focusedId == id,
        dimmed: q.nodeDimmed(id),
        saving: q.saving(id),
        notSaved: q.saveFailure(id) != null,
        reward: match?.badge,
        rewardLabel: item != null && match != null
            ? match.accessibleLabel(q.itemName(item))
            : null,
        onSelect: () => _pick(id),
        onDetails: () => _details(id),
        onMenu: (event) => _openMenu(id, event.globalPosition),
      ),
    );
  }
}

class _QuestPane extends StatelessWidget {
  const _QuestPane({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.ember;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(EmberRadius.l),
        border: Border.all(color: colors.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(EmberRadius.l - 1),
          child: child,
        ),
      ),
    );
  }
}

class _TraderChips extends StatefulWidget {
  const _TraderChips({required this.controller});

  final QuestTreeController controller;

  @override
  State<_TraderChips> createState() => _TraderChipsState();
}

class _TraderChipsState extends State<_TraderChips> {
  final _focus = FocusNode(debugLabel: 'Quest traders');
  var _cursor = 0;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.controller;
    final traders = q.traders;
    final colors = context.ember;
    if (traders.isEmpty) return const SizedBox.shrink();
    final cursor = _cursor.clamp(0, traders.length - 1);
    return FocusTraversalGroup(
      child: Focus(
        focusNode: _focus,
        onFocusChange: (focused) => setState(() {
          if (focused) _cursor = math.max(0, traders.indexOf(q.currentTrader!));
        }),
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
            return KeyEventResult.ignored;
          }
          switch (event.logicalKey) {
            case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight:
              setState(
                () => _cursor =
                    (cursor +
                            (event.logicalKey == LogicalKeyboardKey.arrowLeft
                                ? -1
                                : 1))
                        .clamp(0, traders.length - 1),
              );
              return KeyEventResult.handled;
            case LogicalKeyboardKey.enter ||
                LogicalKeyboardKey.numpadEnter ||
                LogicalKeyboardKey.space:
              q.switchTrader(traders[cursor].id);
              return KeyEventResult.handled;
            default:
              return KeyEventResult.ignored;
          }
        },
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final (index, trader) in traders.indexed)
              _chip(
                context,
                colors,
                trader,
                _focus.hasFocus && index == cursor,
                () {
                  q.switchTrader(trader.id);
                  setState(() => _cursor = index);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    EmberColors colors,
    QuestTrader trader,
    bool focused,
    VoidCallback pick,
  ) {
    final q = widget.controller;
    final selected = q.currentTrader == trader;
    final hits = q.matchCount(trader.id);
    const pill = StadiumBorder();
    final shape = pill.copyWith(
      side: BorderSide(
        color: selected ? colors.inkSecondary : colors.hairlineStrong,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        key: ValueKey('quest-trader-${trader.id ?? 'other'}'),
        color: selected ? colors.raised : Colors.transparent,
        shape: shape,
        child: InkWell(
          customBorder: pill,
          canRequestFocus: false,
          onTap: pick,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: focused
                  ? pill.copyWith(
                      side: BorderSide(color: colors.focus, width: 2),
                    )
                  : pill,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    trader.name,
                    style: EmberType.label.copyWith(
                      color: selected ? colors.ink : colors.inkSecondary,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${trader.questCount}',
                    style: EmberType.label.copyWith(color: colors.inkTertiary),
                  ),
                  if (hits != 0) ...[
                    const SizedBox(width: 6),
                    Tooltip(
                      message: '$hits rewarding quests',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            questRewardIcon,
                            size: 11,
                            color: colors.inkSecondary,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '$hits',
                            style: EmberType.label.copyWith(color: colors.ink),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RewardChip extends StatelessWidget {
  const _RewardChip({required this.name, required this.clear});
  final String name;
  final VoidCallback clear;

  @override
  Widget build(BuildContext context) {
    final colors = context.ember;
    return InputChip(
      label: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      avatar: Icon(questRewardIcon, color: colors.inkSecondary, size: 14),
      onDeleted: clear,
      deleteButtonTooltipMessage: 'Clear reward filter',
      deleteIcon: const Icon(Icons.close, size: 14),
      backgroundColor: colors.raised,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final colors = context.ember;
    final meta = EmberType.label.copyWith(color: colors.inkTertiary);
    Widget entry(Widget icon, String word) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 5),
        Text(word, style: meta),
      ],
    );
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      children: [
        for (final state in [null, ...questEditStates])
          entry(QuestStateGlyph(state), questStateWord(state)),
        entry(
          CustomPaint(
            size: const Size(22, 12),
            painter: QuestBorder(
              color: colors.inkTertiary,
              radius: 4,
              dashed: true,
            ),
          ),
          'Other trader',
        ),
      ],
    );
  }
}

class _QuestBanner extends StatelessWidget {
  const _QuestBanner({required this.title, required this.message, this.action});
  final String title;
  final String message;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.ember;
    final error = action != null;
    final ink = error ? colors.errInk : colors.warnInk;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: error ? colors.errBg : colors.warnBg,
        border: Border.all(color: error ? colors.errLine : colors.warnLine),
        borderRadius: BorderRadius.circular(EmberRadius.l),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              error ? Icons.error_outline : Icons.info_outline,
              color: ink,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: EmberType.control.copyWith(color: ink)),
                  Text(message, style: EmberType.body.copyWith(color: ink)),
                  if (action != null) ...[
                    const SizedBox(height: 6),
                    OutlinedButton(
                      onPressed: action,
                      child: const Text('Open item data in Settings'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
