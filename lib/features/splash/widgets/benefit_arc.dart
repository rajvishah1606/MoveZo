import 'package:flutter/material.dart';

/// The dashed blue arc behind the Smart Logistics benefit cards. It runs from
/// [start], through [through], to [end] (all in the overlay's own coordinates)
/// as a smooth curve with a blue-to-transparent gradient.
class BenefitArc extends StatelessWidget {
  const BenefitArc({
    super.key,
    required this.start,
    required this.through,
    required this.end,
  });

  /// Width of the content column the overlay is designed for (Figma).
  static const double maxOverlayWidth = 352;

  final Offset start;
  final Offset through;
  final Offset end;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        key: const ValueKey('splash-logistics-dashed-connector'),
        painter: _BenefitArcPainter(start, through, end),
      ),
    );
  }
}

class _BenefitArcPainter extends CustomPainter {
  const _BenefitArcPainter(this.start, this.through, this.end);

  final Offset start;
  final Offset through;
  final Offset end;

  @override
  void paint(Canvas canvas, Size size) {
    // A quadratic curve passes through its midpoint at (start + 2c + end) / 4,
    // so this control point makes it pass through `through` at t = 0.5.
    final control = through * 2 - (start + end) / 2;
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1648FF), Color(0x00262AC1)],
      ).createShader(Offset.zero & size)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      const dashLength = 14.0;
      const gapLength = 18.0;
      while (distance < metric.length) {
        final stop = (distance + dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, stop), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BenefitArcPainter old) =>
      old.start != start || old.through != through || old.end != end;
}
