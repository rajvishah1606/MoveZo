import 'package:flutter/material.dart';

import 'route_point_marker.dart';

/// One place of a pickup → stops → drop list: its dot beside the first line
/// of [child], joined to the places before and after by one dashed line.
///
/// Every route in the app is drawn with it, so the dots always have the same
/// size, colours and alignment: blue pickup, amber stop, red drop.
class RouteRailRow extends StatelessWidget {
  const RouteRailRow({
    required this.color,
    required this.lineHeight,
    required this.child,
    this.first = false,
    this.last = false,
    this.spacing = 8,
    this.topInset = 0,
    this.marker,
    super.key,
  });

  final Color color;

  /// Height of the child's first text line (font size × line height), before
  /// the phone's text scaling: the dot is centred on it.
  final double lineHeight;

  /// No line above the first place, and none below the last.
  final bool first;
  final bool last;

  /// Space between this place and the next.
  final double spacing;

  /// Space the child keeps above its first line, e.g. a box's padding.
  final double topInset;

  /// Replaces the dot, e.g. a stop's number badge.
  final Widget? marker;
  final Widget child;

  /// Width of the dot and its gap: where the text starts.
  static const double indent = 16;
  static const double _center = RoutePointMarker.defaultDotSize / 2;

  @override
  Widget build(BuildContext context) {
    final dotY =
        topInset + MediaQuery.textScalerOf(context).scale(lineHeight) / 2;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _RailPainter(
              color: marker == null ? color : null,
              dotY: dotY,
              lineAbove: !first,
              lineBelow: !last,
            ),
          ),
        ),
        if (marker != null)
          Positioned(
            left: _center,
            top: dotY,
            child: FractionalTranslation(
              translation: const Offset(-0.5, -0.5),
              child: marker,
            ),
          ),
        Padding(
          padding: EdgeInsets.only(left: indent, bottom: last ? 0 : spacing),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ],
    );
  }
}

class _RailPainter extends CustomPainter {
  const _RailPainter({
    required this.color,
    required this.dotY,
    required this.lineAbove,
    required this.lineBelow,
  });

  /// Null while a marker widget stands in for the dot.
  final Color? color;
  final double dotY;
  final bool lineAbove;
  final bool lineBelow;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = RoutePointMarker.defaultDotSize / 2;
    const x = RouteRailRow._center;
    final line = Paint()
      ..color = const Color(0xFFC4C4C4)
      ..strokeWidth = 1;
    void dashes(double from, double to) {
      // Whole dashes only: a cut one would join the next place's first dash.
      for (var y = from; y + 3 <= to; y += 5) {
        canvas.drawLine(Offset(x, y), Offset(x, y + 3), line);
      }
    }

    final clear = color == null ? 9.0 : radius + 2;
    if (lineAbove) dashes(1, dotY - clear);
    if (lineBelow) dashes(dotY + clear, size.height);
    if (color case final color?) {
      canvas.drawCircle(Offset(x, dotY), radius, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.color != color ||
      old.dotY != dotY ||
      old.lineAbove != lineAbove ||
      old.lineBelow != lineBelow;
}
