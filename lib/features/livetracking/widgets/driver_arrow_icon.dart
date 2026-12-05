import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// The driver's map marker: a blue navigation arrow pointing up, as in Google
/// Maps. Use it as a flat marker with `rotation: heading` so it turns with
/// the driver.
class DriverArrowIcon {
  const DriverArrowIcon._();

  static const _blue = Color(0xFF1A73E8);
  static const _logicalSize = 44.0;
  static Future<BitmapDescriptor?>? _cached;

  /// Rendered once and reused; null if it could not be drawn (the caller
  /// then keeps another icon).
  static Future<BitmapDescriptor?> load() => _cached ??= _render();

  static Future<BitmapDescriptor?> _render() async {
    try {
      const scale = 3.0;
      const px = _logicalSize * scale;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const c = px / 2;
      // Arrow pointing up with a notch at the back.
      final arrow = Path()
        ..moveTo(c, 5 * scale)
        ..lineTo(c + 13 * scale, px - 7 * scale)
        ..lineTo(c, px - 14 * scale)
        ..lineTo(c - 13 * scale, px - 7 * scale)
        ..close();
      canvas.drawPath(
        arrow.shift(Offset(0, 1.5 * scale)),
        Paint()
          ..color = const Color(0x55000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5 * scale),
      );
      canvas.drawPath(arrow, Paint()..color = _blue);
      canvas.drawPath(
        arrow,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * scale
          ..strokeJoin = StrokeJoin.round,
      );
      final image = await recorder.endRecording().toImage(
        px.round(),
        px.round(),
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return null;
      return BitmapDescriptor.bytes(
        Uint8List.view(data.buffer),
        width: _logicalSize,
        height: _logicalSize,
      );
    } catch (_) {
      return null;
    }
  }
}
