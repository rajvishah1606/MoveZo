import 'package:flutter/material.dart';

/// Pickup / stop / drop marker used wherever a route is listed, in the
/// Movezo dot style (Vehicle Selection design): a solid blue dot for pickup,
/// a solid red dot for drop and an amber dot for intermediate stops, joined
/// by the screens' grey dashed lines.
///
/// [size] is the square the dot is centred in (so rows and dashed connectors
/// keep their alignment); the dot itself is [dotSize].
class RoutePointMarker extends StatelessWidget {
  const RoutePointMarker.pickup({
    this.size = 24,
    this.dotSize = defaultDotSize,
    super.key,
  }) : color = pickupColor,
       stopNumber = null;

  const RoutePointMarker.drop({
    this.size = 24,
    this.dotSize = defaultDotSize,
    super.key,
  }) : color = dropColor,
       stopNumber = null;

  const RoutePointMarker.stop(
    int this.stopNumber, {
    this.size = 24,
    this.dotSize = defaultDotSize,
    super.key,
  }) : color = stopColor;

  /// The one dot size of every route in the app.
  static const double defaultDotSize = 8;

  static const pickupColor = Color(0xFF1648FF);
  static const dropColor = Color(0xFFEF4444);
  static const stopColor = Color(0xFFF59E0B);

  /// Square the dot is centred in.
  final double size;

  /// Dot diameter.
  final double dotSize;
  final Color color;

  /// Stop number (for semantics; the dot itself shows no text).
  final int? stopNumber;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Center(
      child: Container(
        width: dotSize,
        height: dotSize,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    ),
  );
}
