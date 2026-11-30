import 'package:flutter/material.dart';

class MovezoDashedLine extends StatelessWidget {
  const MovezoDashedLine({
    super.key,
    this.axis = Axis.horizontal,
    this.color = const Color(0xFFD1D5DB),
    this.thickness = 1.5,
    this.dashLength = 5,
    this.gapLength = 5,
  });

  final Axis axis;
  final Color color;
  final double thickness;
  final double dashLength;
  final double gapLength;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: axis == Axis.vertical ? thickness : null,
    height: axis == Axis.horizontal ? thickness : null,
    child: CustomPaint(
      painter: _DashedLinePainter(
        axis: axis,
        color: color,
        thickness: thickness,
        dashLength: dashLength,
        gapLength: gapLength,
      ),
    ),
  );
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({
    required this.axis,
    required this.color,
    required this.thickness,
    required this.dashLength,
    required this.gapLength,
  });

  final Axis axis;
  final Color color;
  final double thickness;
  final double dashLength;
  final double gapLength;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round;
    final length = axis == Axis.horizontal ? size.width : size.height;
    var position = 0.0;

    while (position < length) {
      final end = (position + dashLength).clamp(0.0, length);
      final startOffset = axis == Axis.horizontal
          ? Offset(position, size.height / 2)
          : Offset(size.width / 2, position);
      final endOffset = axis == Axis.horizontal
          ? Offset(end, size.height / 2)
          : Offset(size.width / 2, end);
      canvas.drawLine(startOffset, endOffset, paint);
      position += dashLength + gapLength;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      axis != oldDelegate.axis ||
      color != oldDelegate.color ||
      thickness != oldDelegate.thickness ||
      dashLength != oldDelegate.dashLength ||
      gapLength != oldDelegate.gapLength;
}
