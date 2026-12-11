import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Where one intermediate stop stands in the trip.
enum StopState { completed, active, upcoming }

/// Colours of the stop states, shared by the map markers, the route card and
/// the progress panel: completed green, active blue, upcoming grey.
class StopColors {
  const StopColors._();

  static const completed = Color(0xFF16A34A);
  static const active = Color(0xFF1A73E8);
  static const upcoming = Color(0xFF94A3B8);

  static Color of(StopState state) => switch (state) {
    StopState.completed => completed,
    StopState.active => active,
    StopState.upcoming => upcoming,
  };
}

/// How many intermediate stops the server says the driver has finished, read
/// from a trip payload (`trip:status`, `GET /tracking/{id}`, `GET /trips/{id}`).
///
/// Accepts a count (`completedStops`, `stopsCompleted`, `completedStopCount`),
/// the 0-based active stop (`currentStopIndex`, `activeStopIndex`,
/// `nextStopIndex` = stops already done) or a `stops` list (also under
/// `route`) whose entries carry a `status` / `completedAt`. Null when the
/// payload says nothing about stops.
int? completedStopsFrom(Map<String, dynamic> data) {
  for (final key in const [
    'completedStops',
    'stopsCompleted',
    'completedStopCount',
  ]) {
    final value = data[key];
    if (value is num) return value.toInt();
    if (value is List) return value.length;
  }
  for (final key in const [
    'currentStopIndex',
    'activeStopIndex',
    'nextStopIndex',
  ]) {
    final value = data[key];
    if (value is num) return value.toInt();
  }
  final route = data['route'];
  final stops = data['stops'] ?? (route is Map ? route['stops'] : null);
  if (stops is! List || stops.isEmpty) return null;
  var done = 0;
  var sawStatus = false;
  for (final stop in stops) {
    if (stop is! Map) continue;
    final status = stop['status']?.toString().trim().toLowerCase();
    final completedAt = stop['completedAt'] ?? stop['departedAt'];
    if (status != null || completedAt != null) sawStatus = true;
    if (const {
          'completed',
          'complete',
          'done',
          'reached',
          'visited',
          'departed',
        }.contains(status) ||
        (completedAt != null && completedAt.toString().isNotEmpty)) {
      done++;
    }
  }
  return sawStatus ? done : null;
}

/// Numbered pin icons for the Live Tracking map, one per stop state.
class StopMarkerIcons {
  const StopMarkerIcons._();

  /// Draws the pin for stop [number] in the colour of [state]. A completed
  /// stop keeps its number so the stop stays identifiable.
  static Future<BitmapDescriptor?> create(int number, StopState state) async {
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(72, 88);
      final paint = Paint()..color = StopColors.of(state);
      canvas.drawCircle(const Offset(36, 36), 28, paint);
      canvas.drawPath(
        Path()
          ..moveTo(22, 55)
          ..lineTo(36, 78)
          ..lineTo(50, 55)
          ..close(),
        paint,
      );
      final painter = TextPainter(
        text: TextSpan(
          text: '$number',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(36 - painter.width / 2, 36 - painter.height / 2),
      );
      final image = await recorder.endRecording().toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return null;
      return BitmapDescriptor.bytes(
        data.buffer.asUint8List(),
        width: 36,
        height: 44,
      );
    } catch (_) {
      return null;
    }
  }
}
