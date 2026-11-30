import 'package:material_ui/material_ui.dart';

import '../../application/quest_tree_controller.dart';
import '../../domain/local_progress.dart';
import '../ember/ember_tokens.dart';
import '../ember/theme_access.dart';
import 'quest_tree_layout.dart';
import 'quest_visuals.dart';

/// The cached painted routes of one width-independent chain layout.
class QuestEdgePaths {
  /// Builds paths only when the chain layout changes, not on progress updates.
  QuestEdgePaths(List<QuestRoutedEdge> edges)
    : _routes = edges.map(_PaintedEdge.new).toList(growable: false);

  final List<_PaintedEdge> _routes;
}

class _PaintedEdge {
  _PaintedEdge(this.route) {
    final segments = route.segments;
    final path = Path()
      ..moveTo(segments.first.start.dx, segments.first.start.dy);
    for (final segment in segments) {
      switch (segment) {
        case QuestCubicSegment(:final control1, :final control2, :final end):
          path.cubicTo(
            control1.dx,
            control1.dy,
            control2.dx,
            control2.dy,
            end.dx,
            end.dy,
          );
        case QuestStraightSegment(:final end):
          path.lineTo(end.dx, end.dy);
      }
    }
    stroke = route.edge.dashed ? dashQuestPath(path, on: 5, off: 4) : path;
    final a = route.arrow;
    arrow = Path()
      ..moveTo(a.tip.dx, a.tip.dy)
      ..lineTo(a.upper.dx, a.upper.dy)
      ..lineTo(a.lower.dx, a.lower.dy)
      ..close();
  }

  final QuestRoutedEdge route;
  late final Path stroke;
  late final Path arrow;
}

/// Draws only dependency lines and arrowheads, behind the actual node widgets.
class QuestGraphEdges extends CustomPainter {
  /// Creates a painter over cached routes.
  QuestGraphEdges(this.paths, this.controller, this.colors)
    : super(repaint: controller);

  /// The paths built from the current chain geometry.
  final QuestEdgePaths paths;

  /// Supplies the selected path and reward dimming.
  final QuestTreeController controller;

  /// The active theme's line roles.
  final EmberColors colors;

  /// The routed geometry, with the same paths the painter consumes.
  Iterable<QuestRoutedEdge> get routes =>
      paths._routes.map((edge) => edge.route);

  /// The width of a painted route in the current selection.
  double strokeWidth(QuestViewEdge edge) => _marked(edge) ? 2 : 1.5;

  bool _marked(QuestViewEdge edge) =>
      controller.onPath(edge.from) && controller.onPath(edge.to);

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()..style = PaintingStyle.stroke;
    final fill = Paint();
    for (final path in paths._routes) {
      final edge = path.route.edge;
      final marked = _marked(edge);
      var color = marked ? colors.accent : colors.inkSecondary;
      if (controller.edgeDimmed(edge)) color = color.withValues(alpha: .45);
      pen
        ..strokeWidth = marked ? 2 : 1.5
        ..color = color;
      canvas.drawPath(path.stroke, pen);
      canvas.drawPath(path.arrow, fill..color = color);
    }
  }

  @override
  bool shouldRepaint(QuestGraphEdges oldDelegate) =>
      oldDelegate.paths != paths ||
      oldDelegate.controller != controller ||
      oldDelegate.colors != colors;
}

/// One drawn quest, including the optional owner and reward badge.
class QuestCanvasNode extends StatefulWidget {
  /// Creates a node using the screen's shared graph focus and gestures.
  const QuestCanvasNode({
    super.key,
    required this.name,
    required this.trader,
    required this.state,
    required this.selected,
    required this.onPath,
    required this.focused,
    required this.dimmed,
    required this.saving,
    required this.notSaved,
    required this.reward,
    required this.rewardLabel,
    required this.onSelect,
    required this.onDetails,
    required this.onMenu,
  });

  /// The task label, also used for its tooltip.
  final String name;

  /// A trader label only for external nodes.
  final String? trader;

  /// The recorded state from the current projection.
  final ProgressTaskStatus? state;

  /// Whether this is the selected quest.
  final bool selected;

  /// Whether this quest belongs to the selected path.
  final bool onPath;

  /// Whether the graph has keyboard focus on this node.
  final bool focused;

  /// Whether the active highlight makes this node recede.
  final bool dimmed;

  /// Whether the task register is being edited.
  final bool saving;

  /// Whether the last Quests edit was not saved in the active scope.
  final bool notSaved;

  /// The optional filter badge text.
  final String? reward;

  /// The badge's separate accessible label.
  final String? rewardLabel;

  /// Selects the quest without opening details.
  final VoidCallback onSelect;

  /// Selects the quest and opens its inspector.
  final VoidCallback onDetails;

  /// Opens the quest menu at the pointer.
  final ValueChanged<TapDownDetails> onMenu;

  @override
  State<QuestCanvasNode> createState() => _QuestCanvasNodeState();
}

class _QuestCanvasNodeState extends State<QuestCanvasNode> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.ember;
    final state = widget.state;
    final finished = state == ProgressTaskStatus.finished;
    final failed = state == ProgressTaskStatus.failed;
    final external = widget.trader != null;
    final color = widget.onPath
        ? colors.accentLine
        : failed
        ? colors.errLine
        : finished && !external
        ? colors.hairline
        : colors.hairlineStrong;
    final fill = widget.selected
        ? colors.accentSoft
        : _hover
        ? colors.hover
        : external
        ? Colors.transparent
        : finished || failed
        ? colors.panel
        : colors.raised;
    final stateWord = widget.saving
        ? 'Saving…'
        : widget.notSaved
        ? 'Not saved'
        : questStateWord(state);
    final trader = widget.trader;
    final tag = widget.reward;
    final showState = widget.saving || widget.notSaved;
    final stateStyle = EmberType.label.copyWith(
      color: widget.notSaved ? colors.errInk : colors.inkSecondary,
    );
    final label = trader == null
        ? '${widget.name}, $stateWord'
        : '${widget.name}, $trader, $stateWord';
    return Opacity(
      opacity: widget.dimmed ? .32 : 1,
      child: Semantics(
        key: widget.key is ValueKey<String>
            ? ValueKey('${(widget.key! as ValueKey<String>).value}-semantics')
            : null,
        container: true,
        explicitChildNodes: true,
        label: label,
        selected: widget.selected,
        button: true,
        onTap: widget.onSelect,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: widget.onSelect,
            onDoubleTap: widget.onDetails,
            onSecondaryTapDown: widget.onMenu,
            child: CustomPaint(
              foregroundPainter: widget.focused
                  ? _FocusOutline(colors.focus)
                  : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(EmberRadius.m),
                child: ColoredBox(
                  color: fill,
                  child: CustomPaint(
                    painter: QuestBorder(
                      color: color,
                      radius: EmberRadius.m,
                      dashed: external,
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (widget.selected)
                          Positioned(
                            top: 0,
                            bottom: 0,
                            left: 0,
                            width: 3,
                            child: ColoredBox(color: colors.accent),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            children: [
                              QuestStateGlyph(state),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ExcludeSemantics(
                                  child: Tooltip(
                                    message: widget.name,
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (trader != null)
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  trader,
                                                  style: EmberType.label
                                                      .copyWith(
                                                        color:
                                                            colors.inkTertiary,
                                                      ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (showState)
                                                Flexible(
                                                  child: Text(
                                                    stateWord,
                                                    style: stateStyle,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        Text(
                                          widget.name,
                                          key: const ValueKey(
                                            'quest-node-label',
                                          ),
                                          style: questNodeLabelStyle.copyWith(
                                            color: finished
                                                ? colors.inkTertiary
                                                : external || failed
                                                ? colors.inkSecondary
                                                : colors.ink,
                                          ),
                                          maxLines:
                                              external ||
                                                  widget.saving ||
                                                  widget.notSaved
                                              ? 1
                                              : 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (trader == null && showState)
                                          Text(
                                            stateWord,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: stateStyle,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (tag != null) ...[
                                const SizedBox(width: 5),
                                Semantics(
                                  container: true,
                                  excludeSemantics: true,
                                  label: widget.rewardLabel,
                                  child: _Badge(tag),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.ember;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.raised,
        border: Border.all(color: c.hairlineStrong),
        borderRadius: BorderRadius.circular(EmberRadius.s),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(questRewardIcon, color: c.inkSecondary, size: 11),
            const SizedBox(width: 3),
            Text(text, style: EmberType.label.copyWith(color: c.ink)),
          ],
        ),
      ),
    );
  }
}

class _FocusOutline extends CustomPainter {
  const _FocusOutline(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).inflate(3),
        const Radius.circular(EmberRadius.m + 3),
      ),
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_FocusOutline oldDelegate) => oldDelegate.color != color;
}
