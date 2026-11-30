import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// The driver's map marker: a blue two-wheeler in a white round badge.
class DriverBikeIcon {
  const DriverBikeIcon._();

  static const _blue = Color(0xFF1648FF);
  static const _logicalSize = 46.0;
  static Future<BitmapDescriptor?>? _cached;

  /// Rendered once and reused; null if the icon could not be drawn (the
  /// caller then keeps the default pin).
  static Future<BitmapDescriptor?> load() => _cached ??= _render();

  static Future<BitmapDescriptor?> _render() async {
    try {
      const scale = 3.0;
      const px = _logicalSize * scale;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const center = Offset(px / 2, px / 2);
      const radius = px / 2 - 5 * scale;

      canvas.drawCircle(
        center.translate(0, 1.5 * scale),
        radius,
        Paint()
          ..color = const Color(0x33000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3 * scale),
      );
      canvas.drawCircle(center, radius, Paint()..color = Colors.white);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = _blue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * scale,
      );

      final glyph = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(Icons.two_wheeler.codePoint),
          style: TextStyle(
            fontFamily: Icons.two_wheeler.fontFamily,
            package: Icons.two_wheeler.fontPackage,
            fontSize: 24 * scale,
            color: _blue,
          ),
        ),
      )..layout();
      glyph.paint(canvas, center - Offset(glyph.width / 2, glyph.height / 2));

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
