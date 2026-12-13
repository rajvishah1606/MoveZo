import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/utils/vehicle_asset.dart';

/// A drawn map marker and the point of it that sits on the place.
typedef MapPin = ({BitmapDescriptor icon, Offset anchor});

const _blueTop = Color(0xFF1648FF);
const _blueBottom = Color(0xFF262AC1);

/// Paints the blue teardrop with the vehicle in its white circle, with the
/// tip at ([tip]). [vehicle] null draws a truck glyph.
void paintVehiclePin(
  Canvas canvas, {
  required Offset tip,
  required double width,
  ui.Image? vehicle,
}) {
  final radius = width / 2;
  final height = width * 1.28;
  final center = Offset(tip.dx, tip.dy - height + radius);
  final bounds = Rect.fromLTRB(
    tip.dx - radius,
    tip.dy - height,
    tip.dx + radius,
    tip.dy,
  );
  final drop = Path()
    ..moveTo(tip.dx, tip.dy)
    ..cubicTo(
      tip.dx - radius * 0.35,
      tip.dy - height * 0.16,
      center.dx - radius,
      center.dy + radius * 0.75,
      center.dx - radius,
      center.dy,
    )
    ..arcToPoint(
      Offset(center.dx + radius, center.dy),
      radius: Radius.circular(radius),
    )
    ..cubicTo(
      center.dx + radius,
      center.dy + radius * 0.75,
      tip.dx + radius * 0.35,
      tip.dy - height * 0.16,
      tip.dx,
      tip.dy,
    )
    ..close();
  canvas.drawPath(
    drop,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_blueTop, _blueBottom],
      ).createShader(bounds),
  );
  final inner = radius * 0.82;
  canvas.drawCircle(center, inner, Paint()..color = Colors.white);
  if (vehicle != null) {
    canvas
      ..save()
      ..clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: inner)),
      );
    paintImage(
      canvas: canvas,
      rect: Rect.fromCenter(
        center: center,
        width: inner * 1.6,
        height: inner * 1.4,
      ),
      image: vehicle,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    canvas.restore();
    return;
  }
  final glyph = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: String.fromCharCode(Icons.local_shipping.codePoint),
      style: TextStyle(
        fontFamily: Icons.local_shipping.fontFamily,
        fontSize: inner * 1.1,
        color: _blueTop,
      ),
    ),
  )..layout();
  glyph.paint(canvas, center - Offset(glyph.width / 2, glyph.height / 2));
}

/// The vehicle markers and place pins of Finding Driver and Live Tracking
/// (Figma iPhone 17 - 167, 168, 171 and 173).
class MapPinIcons {
  const MapPinIcons._();

  static const pickupColor = Color(0xFF1B8A1B);
  static const dropColor = Color(0xFFEF3B33);
  static const _scale = 3.0;

  static final Map<String, Future<MapPin?>> _cache = {};
  static final Map<String, Future<ui.Image?>> _vehicles = {};

  /// The bundled picture of [vehicleClass] (a bike when unknown), decoded for
  /// painting; null when it cannot be read.
  static Future<ui.Image?> vehicleImage(String? vehicleClass) {
    final asset = vehicleAssetFor(vehicleClass) ?? CommonImages.vehicleBike;
    return _vehicles[asset] ??= () async {
      try {
        final data = await rootBundle.load(asset);
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(),
          targetWidth: 160,
        );
        return (await codec.getNextFrame()).image;
      } catch (_) {
        return null;
      }
    }();
  }

  /// Small pin over a dot: green pickup, red drop.
  static Future<MapPin?> place(Color color) =>
      _cache['place-${color.toARGB32()}'] ??= _draw(const Size(22, 34), (
        canvas,
      ) {
        const center = Offset(11, 9);
        final paint = Paint()..color = color;
        canvas
          ..drawPath(
            Path()
              ..moveTo(11, 24)
              ..quadraticBezierTo(3, 15, 3, 9)
              ..arcToPoint(
                const Offset(19, 9),
                radius: const Radius.circular(8),
              )
              ..quadraticBezierTo(19, 15, 11, 24)
              ..close(),
            paint,
          )
          ..drawCircle(center, 3.2, Paint()..color = Colors.white)
          ..drawCircle(const Offset(11, 29), 3.8, Paint()..color = Colors.white)
          ..drawCircle(const Offset(11, 29), 2.8, paint);
      }, const Offset(11, 29));

  /// The driver's teardrop, with a blue pill such as "2 min left" beside it.
  static Future<MapPin?> driver(String? vehicleClass, {String label = ''}) {
    final asset = vehicleAssetFor(vehicleClass) ?? CommonImages.vehicleBike;
    final key = 'driver-$asset-$label';
    final cached = _cache[key];
    if (cached != null) return cached;
    // The label counts down: do not keep every minute of a long trip.
    if (_cache.length > 40) {
      _cache.removeWhere((key, _) => key.startsWith('driver-'));
    }
    return _cache[key] = () async {
      final vehicle = await vehicleImage(vehicleClass);
      const pinWidth = 36.0;
      const pinHeight = pinWidth * 1.28;
      const tip = Offset(pinWidth / 2 + 2, pinHeight + 2);
      final text = label.isEmpty
          ? null
          : (TextPainter(
              textDirection: TextDirection.ltr,
              text: TextSpan(
                text: label,
                style: const TextStyle(
                  fontFamily: Fonts.fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            )..layout());
      final width = pinWidth + 4 + (text == null ? 0 : text.width + 32);
      return _draw(Size(width, pinHeight + 8), (canvas) {
        paintVehiclePin(canvas, tip: tip, width: pinWidth, vehicle: vehicle);
        canvas
          ..drawCircle(tip, 3.6, Paint()..color = Colors.white)
          ..drawCircle(tip, 2.6, Paint()..color = _blueTop);
        if (text == null) return;
        final pill = Rect.fromLTWH(pinWidth + 8, 6, text.width + 24, 28);
        canvas.drawRRect(
          RRect.fromRectAndRadius(pill, const Radius.circular(14)),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_blueTop, _blueBottom],
            ).createShader(pill),
        );
        text.paint(
          canvas,
          pill.center - Offset(text.width / 2, text.height / 2),
        );
      }, tip);
    }();
  }

  static Future<MapPin?> _draw(
    Size size,
    void Function(Canvas canvas) paint,
    Offset anchor,
  ) async {
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(_scale);
      paint(canvas);
      final image = await recorder.endRecording().toImage(
        (size.width * _scale).ceil(),
        (size.height * _scale).ceil(),
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return null;
      return (
        icon: BitmapDescriptor.bytes(
          data.buffer.asUint8List(),
          width: size.width,
          height: size.height,
        ),
        anchor: Offset(anchor.dx / size.width, anchor.dy / size.height),
      );
    } catch (_) {
      return null;
    }
  }
}
