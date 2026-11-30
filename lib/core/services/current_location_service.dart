import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../utils/app_logger.dart';

class CurrentLocationData {
  const CurrentLocationData({
    required this.latitude,
    required this.longitude,
    required this.address,
    this.city = '',
    this.pin = '',
    this.state = '',
  });

  final double latitude;
  final double longitude;
  final String address;
  final String city;
  final String pin;
  final String state;
}

/// Why a current-location lookup failed, so callers can offer the right fix.
enum CurrentLocationIssue {
  /// Device-wide Location Services / GPS is switched off.
  serviceOff,

  /// The app's location permission was denied but can be requested again.
  permissionDenied,

  /// The permission can only be granted from the app's system settings.
  permissionDeniedForever,

  /// Location is enabled but no position could be obtained.
  unavailable,
}

class CurrentLocationException implements Exception {
  const CurrentLocationException(
    this.message, {
    this.issue = CurrentLocationIssue.unavailable,
  });

  final String message;
  final CurrentLocationIssue issue;

  /// Whether the customer must change a system setting before retrying.
  bool get needsSettings =>
      issue == CurrentLocationIssue.serviceOff ||
      issue == CurrentLocationIssue.permissionDeniedForever;

  @override
  String toString() => message;
}

/// Resolves one reliable pickup-location snapshot.
///
/// Tries, in order: a recent (under 2 minutes) last-known fix, a fresh
/// high-accuracy (GPS) fix, a medium-accuracy (Wi-Fi / cell) fix that works
/// indoors where GPS often cannot get a first fix in time, and finally any
/// last-known fix. Each failure is logged. Reverse-geocoding is deliberately
/// best-effort: valid coordinates are never discarded merely because an
/// address lookup is unavailable.
class CurrentLocationService {
  const CurrentLocationService({GeolocatorPlatform? platform})
    : _platform = platform;

  /// Injectable for tests; defaults to the registered plugin.
  final GeolocatorPlatform? _platform;

  GeolocatorPlatform get _geo => _platform ?? GeolocatorPlatform.instance;

  static const recentFixAge = Duration(minutes: 2);
  static const gpsTimeLimit = Duration(seconds: 10);
  static const networkTimeLimit = Duration(seconds: 15);

  /// Opens the system screen that fixes [issue]: Location Services for
  /// [CurrentLocationIssue.serviceOff], the app's settings for a permanently
  /// denied permission. Returns whether a settings screen was opened.
  Future<bool> openSettingsFor(CurrentLocationIssue issue) async {
    try {
      switch (issue) {
        case CurrentLocationIssue.serviceOff:
          return await _geo.openLocationSettings();
        case CurrentLocationIssue.permissionDeniedForever:
          return await _geo.openAppSettings();
        case CurrentLocationIssue.permissionDenied:
        case CurrentLocationIssue.unavailable:
          return false;
      }
    } catch (_) {
      return false;
    }
  }

  /// Whether a lookup can run right now without showing any system prompt:
  /// Location Services are on and the permission is already granted.
  ///
  /// Use this from lifecycle callbacks (app resumed). Requesting a permission
  /// itself pauses and resumes the app on Android, so retrying through
  /// [resolve] from `resumed` loops forever when the permission is
  /// permanently denied.
  Future<bool> isReady() async {
    try {
      final permission = await _geo.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return false;
      }
      return await _geo.isLocationServiceEnabled();
    } catch (_) {
      return false;
    }
  }

  Future<CurrentLocationData> resolve() async {
    // Ask for the permission first: the system dialog must appear even when
    // device location is switched off, otherwise a first-time user never sees
    // it (Android and iOS both allow requesting while services are off).
    var permission = await _geo.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _geo.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const CurrentLocationException(
        'Location permission is permanently denied. Enable it in Settings.',
        issue: CurrentLocationIssue.permissionDeniedForever,
      );
    }
    if (permission == LocationPermission.denied) {
      throw const CurrentLocationException(
        'Location permission is required to detect your pickup location.',
        issue: CurrentLocationIssue.permissionDenied,
      );
    }

    if (!await _geo.isLocationServiceEnabled()) {
      throw const CurrentLocationException(
        'Location services are turned off. Please enable Location Services.',
        issue: CurrentLocationIssue.serviceOff,
      );
    }

    final position = await _resolvePosition();

    Placemark? place;
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      ).timeout(const Duration(seconds: 8));
      if (placemarks.isNotEmpty) place = placemarks.first;
    } catch (_) {
      // Coordinates remain valid even when the network geocoder is unavailable.
    }

    final addressParts = <String?>[
      place?.name,
      place?.street,
      place?.subLocality,
      place?.locality,
      place?.administrativeArea,
    ];
    final uniqueParts = <String>[];
    for (final part in addressParts) {
      final value = part?.trim() ?? '';
      if (value.isNotEmpty && !uniqueParts.contains(value)) {
        uniqueParts.add(value);
      }
    }
    final coordinateFallback =
        'Current location (${position.latitude.toStringAsFixed(6)}, '
        '${position.longitude.toStringAsFixed(6)})';

    return CurrentLocationData(
      latitude: position.latitude,
      longitude: position.longitude,
      address: uniqueParts.isEmpty
          ? coordinateFallback
          : uniqueParts.join(', '),
      city: place?.locality ?? place?.subAdministrativeArea ?? '',
      pin: place?.postalCode ?? '',
      state: place?.administrativeArea ?? '',
    );
  }

  Future<Position> _resolvePosition() async {
    final lastKnown = await _lastKnown();
    if (lastKnown != null &&
        DateTime.now().difference(lastKnown.timestamp).abs() < recentFixAge) {
      return lastKnown;
    }

    for (final (accuracy, limit) in const [
      (LocationAccuracy.high, gpsTimeLimit),
      (LocationAccuracy.medium, networkTimeLimit),
    ]) {
      try {
        return await _geo
            .getCurrentPosition(
              locationSettings: LocationSettings(
                accuracy: accuracy,
                timeLimit: limit,
              ),
            )
            // Guard against platforms that ignore timeLimit.
            .timeout(limit + const Duration(seconds: 2));
      } on LocationServiceDisabledException {
        throw const CurrentLocationException(
          'Location services are turned off. Please enable Location Services.',
          issue: CurrentLocationIssue.serviceOff,
        );
      } on PermissionDeniedException {
        throw const CurrentLocationException(
          'Location permission is required to detect your pickup location.',
          issue: CurrentLocationIssue.permissionDenied,
        );
      } catch (error) {
        AppLogger.debug('Location fix ($accuracy) failed: $error');
      }
    }

    if (lastKnown != null) return lastKnown;
    throw const CurrentLocationException(
      'Current location is unavailable. Please try again.',
    );
  }

  Future<Position?> _lastKnown() async {
    try {
      return await _geo.getLastKnownPosition();
    } catch (error) {
      AppLogger.debug('Last known location unavailable: $error');
      return null;
    }
  }
}
