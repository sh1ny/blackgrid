import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/local_progress.dart';
import '../ember/ember_tokens.dart';
import '../ember/theme_access.dart';

/// Player-facing order for the Mark controls and the graph legend.
const questEditStates = [
  ProgressTaskStatus.started,
  ProgressTaskStatus.finished,
  ProgressTaskStatus.failed,
];

/// The measured and painted node label share this font weight and line height.
final questNodeLabelStyle = EmberType.control.copyWith(
  fontWeight: FontWeight.w600,
);

/// The displayed state, never inferred from a prerequisite.
String questStateWord(ProgressTaskStatus? value) => switch (value) {
  null => 'Unknown',
  ProgressTaskStatus.started => 'Started',
  ProgressTaskStatus.finished => 'Finished',
  ProgressTaskStatus.failed => 'Failed',
};

/// The shared recorded-state glyph; the containing control supplies its label.
class QuestStateGlyph extends StatelessWidget {
  /// Draws the glyph for [state], or Unknown when null.
  const QuestStateGlyph(this.state, {super.key});

  /// The recorded state.
  final ProgressTaskStatus? state;

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: ValueKey('quest-state-${questStateWord(state)}'),
    size: const Size.square(14),
    painter: _Glyph(state, context.ember),
  );
}

class _Glyph extends CustomPainter {
  const _Glyph(this.state, this.colors);

  final ProgressTaskStatus? state;
  final EmberColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    const center = Offset(7, 7);
    const ring = Rect.fromLTWH(1.5, 1.5, 11, 11);
    final paint = Paint()
      ..color = colors.inkSecondary
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    switch (state) {
      case null:
        paint.style = PaintingStyle.stroke;
        for (var i = 0; i < 7; i++) {
          canvas.drawArc(ring, i * math.pi * 2 / 7, .52, false, paint);
        }
      case ProgressTaskStatus.started:
        canvas.drawArc(ring, math.pi / 2, math.pi, true, paint);
        canvas.drawCircle(center, 5.5, paint..style = PaintingStyle.stroke);
      case ProgressTaskStatus.finished:
        canvas.drawCircle(center, 6, paint..color = colors.inkTertiary);
        paint.color = colors.panel;
        canvas.drawLine(const Offset(4, 7.2), const Offset(6.1, 9.2), paint);
        canvas.drawLine(const Offset(6.1, 9.2), const Offset(10.2, 4.8), paint);
      case ProgressTaskStatus.failed:
        paint.color = colors.errInk;
        canvas.drawLine(
          const Offset(3.2, 3.2),
          const Offset(10.8, 10.8),
          paint,
        );
        canvas.drawLine(
          const Offset(3.2, 10.8),
          const Offset(10.8, 3.2),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(_Glyph oldDelegate) =>
      oldDelegate.state != state || oldDelegate.colors != colors;
}

/// An outline only, with the same radius when dashed or solid.
class QuestBorder extends CustomPainter {
  /// Configures the node or tag border, independently of its fill.
  const QuestBorder({
    required this.color,
    required this.radius,
    required this.dashed,
  });

  /// The stroke colour.
  final Color color;

  /// The corner radius.
  final double radius;

  /// Whether the stroke is dashed.
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(.5),
      Radius.circular(radius),
    );
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    if (dashed) {
      canvas.drawPath(
        dashQuestPath(Path()..addRRect(rrect), on: 4, off: 3),
        pen,
      );
    } else {
      canvas.drawRRect(rrect, pen);
    }
  }

  @override
  bool shouldRepaint(QuestBorder oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.dashed != dashed;
}

/// Splits a paint path into evenly spaced strokes, continuing around curves.
Path dashQuestPath(Path path, {required double on, required double off}) {
  final dashed = Path();
  for (final metric in path.computeMetrics()) {
    for (var distance = 0.0; distance < metric.length; distance += on + off) {
      dashed.addPath(
        metric.extractPath(distance, math.min(metric.length, distance + on)),
        Offset.zero,
      );
    }
  }
  return dashed;
}

/// The neutral package icon shared by the reward badge and filter chip.
const questRewardIcon = Icons.inventory_2_outlined;
