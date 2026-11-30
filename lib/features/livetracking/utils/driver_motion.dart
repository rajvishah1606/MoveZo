import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Pure helpers that make the driver's marker on Live Tracking steadier and
/// more accurate: GPS jitter is ignored and, on the road to the drop, the
/// position is snapped onto the route line.
class DriverMotion {
  const DriverMotion._();

  /// Movements smaller than this are GPS jitter, not driving.
  static const jitterMeters = 4.0;

  /// A position this close to the route line is treated as being on it.
  static const snapMeters = 35.0;

  static const _earthRadius = 6371000.0;

  /// Great-circle distance in metres.
  static double distanceMeters(LatLng a, LatLng b) {
    final dLat = _rad(b.latitude - a.latitude);
    final dLng = _rad(b.longitude - a.longitude);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(a.latitude)) *
            math.cos(_rad(b.latitude)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * _earthRadius * math.asin(math.min(1, math.sqrt(h)));
  }

  /// The closest point to [point] on [route] when it lies within
  /// [maxMeters]; otherwise [point] unchanged.
  static LatLng snapToRoute(
    LatLng point,
    List<LatLng> route, {
    double maxMeters = snapMeters,
  }) {
    if (route.length < 2) return point;
    // Local equirectangular plane (metres) around the point.
    final cosLat = math.cos(_rad(point.latitude));
    double x(LatLng p) => _rad(p.longitude - point.longitude) * cosLat;
    double y(LatLng p) => _rad(p.latitude - point.latitude);

    var bestDistance = double.infinity;
    LatLng? best;
    for (var i = 0; i < route.length - 1; i++) {
      final ax = x(route[i]);
      final ay = y(route[i]);
      final bx = x(route[i + 1]);
      final by = y(route[i + 1]);
      final dx = bx - ax;
      final dy = by - ay;
      final lengthSquared = dx * dx + dy * dy;
      final t = lengthSquared == 0
          ? 0.0
          : ((-ax) * dx + (-ay) * dy) / lengthSquared;
      final clamped = t.clamp(0.0, 1.0);
      final px = ax + clamped * dx;
      final py = ay + clamped * dy;
      final distance = math.sqrt(px * px + py * py) * _earthRadius;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = LatLng(
          route[i].latitude +
              (route[i + 1].latitude - route[i].latitude) * clamped,
          route[i].longitude +
              (route[i + 1].longitude - route[i].longitude) * clamped,
        );
      }
    }
    return best != null && bestDistance <= maxMeters ? best : point;
  }

  /// What is left of [route] for a driver at [point]: the road distance from
  /// the closest spot on the route to its end (plus the gap to reach that
  /// spot), and the share of the route still ahead (0–1). Null without a
  /// route line.
  static ({double meters, double fraction})? remaining(
    LatLng point,
    List<LatLng> route,
  ) {
    if (route.length < 2) return null;
    var total = 0.0;
    var travelled = 0.0;
    var gap = double.infinity;
    for (var i = 0; i < route.length - 1; i++) {
      final segment = [route[i], route[i + 1]];
      final length = distanceMeters(segment.first, segment.last);
      final closest = snapToRoute(point, segment, maxMeters: double.infinity);
      final distance = distanceMeters(point, closest);
      if (distance < gap) {
        gap = distance;
        travelled = total + distanceMeters(segment.first, closest);
      }
      total += length;
    }
    if (total <= 0) return null;
    final ahead = math.max(0.0, total - travelled);
    return (meters: ahead + gap, fraction: math.min(1.0, ahead / total));
  }

  static LatLng lerp(LatLng from, LatLng to, double t) => LatLng(
    from.latitude + (to.latitude - from.latitude) * t,
    from.longitude + (to.longitude - from.longitude) * t,
  );

  static double _rad(double degrees) => degrees * math.pi / 180;
}
