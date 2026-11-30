import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:movezo/core/services/current_location_service.dart';

Position _position(double lat, double lng, {DateTime? at}) => Position(
  latitude: lat,
  longitude: lng,
  timestamp: at ?? DateTime.now(),
  accuracy: 10,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

/// Answers each `getCurrentPosition` accuracy with a position or an error.
class _FakeGeolocator extends GeolocatorPlatform {
  _FakeGeolocator({
    this.lastKnown,
    this.fixes = const {},
    this.serviceEnabled = true,
    this.permission = LocationPermission.whileInUse,
    this.permissionAfterRequest = LocationPermission.whileInUse,
  });

  final Position? lastKnown;
  final Map<LocationAccuracy, Object> fixes;
  final bool serviceEnabled;
  final LocationPermission permission;
  final LocationPermission permissionAfterRequest;
  final requested = <LocationAccuracy>[];
  var permissionRequests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    permissionRequests++;
    return permissionAfterRequest;
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => lastKnown;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    final accuracy = locationSettings!.accuracy;
    requested.add(accuracy);
    final result = fixes[accuracy];
    if (result is Position) return result;
    throw result ?? TimeoutException('no fix');
  }
}

void main() {
  test('a recent last-known fix is used without waiting for GPS', () async {
    final geo = _FakeGeolocator(lastKnown: _position(23.02, 72.57));
    final data = await CurrentLocationService(platform: geo).resolve();

    expect(data.latitude, 23.02);
    expect(geo.requested, isEmpty);
  });

  test('GPS timing out falls back to a network (medium) fix', () async {
    final geo = _FakeGeolocator(
      fixes: {LocationAccuracy.medium: _position(23.03, 72.58)},
    );
    final data = await CurrentLocationService(platform: geo).resolve();

    expect(data.latitude, 23.03);
    expect(geo.requested, [LocationAccuracy.high, LocationAccuracy.medium]);
  });

  test('an old last-known fix is the final fallback', () async {
    final stale = _position(
      23.04,
      72.59,
      at: DateTime.now().subtract(const Duration(hours: 3)),
    );
    final geo = _FakeGeolocator(lastKnown: stale);
    final data = await CurrentLocationService(platform: geo).resolve();

    expect(data.latitude, 23.04);
    expect(geo.requested, [LocationAccuracy.high, LocationAccuracy.medium]);
  });

  test('no fix at all reports location unavailable', () async {
    final geo = _FakeGeolocator();
    await expectLater(
      CurrentLocationService(platform: geo).resolve(),
      throwsA(
        isA<CurrentLocationException>().having(
          (e) => e.issue,
          'issue',
          CurrentLocationIssue.unavailable,
        ),
      ),
    );
  });

  test('services switched off mid-request report serviceOff', () async {
    final geo = _FakeGeolocator(
      fixes: {LocationAccuracy.high: const LocationServiceDisabledException()},
    );
    await expectLater(
      CurrentLocationService(platform: geo).resolve(),
      throwsA(
        isA<CurrentLocationException>().having(
          (e) => e.issue,
          'issue',
          CurrentLocationIssue.serviceOff,
        ),
      ),
    );
  });

  test('the permission dialog is shown even when location is off', () async {
    final geo = _FakeGeolocator(
      serviceEnabled: false,
      permission: LocationPermission.denied,
    );
    await expectLater(
      CurrentLocationService(platform: geo).resolve(),
      throwsA(
        isA<CurrentLocationException>().having(
          (e) => e.issue,
          'issue',
          CurrentLocationIssue.serviceOff,
        ),
      ),
    );
    expect(geo.permissionRequests, 1);
  });

  test('a denied permission request is reported, not services off', () async {
    final geo = _FakeGeolocator(
      serviceEnabled: false,
      permission: LocationPermission.denied,
      permissionAfterRequest: LocationPermission.denied,
    );
    await expectLater(
      CurrentLocationService(platform: geo).resolve(),
      throwsA(
        isA<CurrentLocationException>().having(
          (e) => e.issue,
          'issue',
          CurrentLocationIssue.permissionDenied,
        ),
      ),
    );
    expect(geo.permissionRequests, 1);
  });

  test('isReady never prompts and needs permission and services', () async {
    final denied = _FakeGeolocator(
      permission: LocationPermission.deniedForever,
    );
    expect(await CurrentLocationService(platform: denied).isReady(), isFalse);
    expect(denied.permissionRequests, 0);

    final off = _FakeGeolocator(serviceEnabled: false);
    expect(await CurrentLocationService(platform: off).isReady(), isFalse);

    final ok = _FakeGeolocator();
    expect(await CurrentLocationService(platform: ok).isReady(), isTrue);
    expect(ok.permissionRequests, 0);
  });
}
