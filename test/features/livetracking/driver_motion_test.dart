import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movezo/features/livetracking/utils/driver_motion.dart';

void main() {
  const route = [LatLng(23.0000, 72.5000), LatLng(23.0000, 72.5100)];

  test('distance is roughly right', () {
    final d = DriverMotion.distanceMeters(
      const LatLng(23.0, 72.5),
      const LatLng(23.0, 72.51),
    );
    expect(d, inInclusiveRange(1000, 1100));
  });

  test('snaps a nearby GPS point onto the route line', () {
    // ~11 m north of the line.
    final snapped = DriverMotion.snapToRoute(
      const LatLng(23.0001, 72.5050),
      route,
    );
    expect(snapped.latitude, closeTo(23.0, 1e-6));
    expect(snapped.longitude, closeTo(72.5050, 1e-4));
  });

  test('keeps a point that is far from the route', () {
    const far = LatLng(23.01, 72.5050);
    expect(DriverMotion.snapToRoute(far, route), far);
  });

  test('no route leaves the point unchanged', () {
    const point = LatLng(23.0, 72.5);
    expect(DriverMotion.snapToRoute(point, const []), point);
  });

  test('remaining distance and share shrink along the route', () {
    const route = [LatLng(23.0, 72.50), LatLng(23.0, 72.52)];
    final start = DriverMotion.remaining(route.first, route)!;
    final half = DriverMotion.remaining(const LatLng(23.0, 72.51), route)!;
    expect(start.fraction, closeTo(1, 0.001));
    expect(half.fraction, closeTo(0.5, 0.001));
    expect(half.meters, closeTo(start.meters / 2, 1));
    expect(DriverMotion.remaining(route.last, route)!.meters, closeTo(0, 1));
    expect(DriverMotion.remaining(route.first, const []), isNull);
  });
}
