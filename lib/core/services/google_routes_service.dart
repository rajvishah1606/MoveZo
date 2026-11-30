import 'dart:async';
import 'dart:convert';

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import '../utils/app_logger.dart';
import 'google_api_headers.dart';

class GoogleRouteResult {
  const GoogleRouteResult({
    required this.points,
    this.distanceMeters,
    this.duration,
  });

  final List<LatLng> points;
  final double? distanceMeters;
  final Duration? duration;

  double? get distanceKm =>
      distanceMeters == null ? null : distanceMeters! / 1000;
}

class GoogleRoutesService {
  GoogleRoutesService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  /// Why the last [routeDetailsThrough] call returned no road, e.g.
  /// `403 PERMISSION_DENIED: Requests from this Android client application
  /// com.movezo.app are blocked.` Null after a successful route. Shown on
  /// the map in debug builds so a rejected API key is visible on device.
  String? lastError;

  Future<List<LatLng>> routeBetween({
    required LatLng origin,
    required LatLng destination,
  }) => routeThrough(points: [origin, destination]);

  Future<List<LatLng>> routeThrough({required List<LatLng> points}) async {
    final result = await routeDetailsThrough(points: points);
    return result?.points ?? const [];
  }

  Future<GoogleRouteResult?> routeDetailsThrough({
    required List<LatLng> points,
  }) async {
    if (points.isEmpty) return const GoogleRouteResult(points: []);
    if (points.length == 1) {
      return GoogleRouteResult(
        points: [points.first],
        distanceMeters: 0,
        duration: Duration.zero,
      );
    }
    final origin = points.first;
    final destination = points.last;
    if (points.every((point) => point == origin)) {
      return GoogleRouteResult(
        points: [origin],
        distanceMeters: 0,
        duration: Duration.zero,
      );
    }

    lastError = null;
    final googleHeaders = await GoogleApiHeaders.forRequest();
    late http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse(
              'https://routes.googleapis.com/directions/v2:computeRoutes',
            ),
            headers: {
              'Content-Type': 'application/json',
              ...googleHeaders,
              'X-Goog-FieldMask':
                  'routes.polyline.encodedPolyline,'
                  'routes.distanceMeters,routes.duration',
            },
            body: jsonEncode({
              'origin': {
                'location': {
                  'latLng': {
                    'latitude': origin.latitude,
                    'longitude': origin.longitude,
                  },
                },
              },
              'destination': {
                'location': {
                  'latLng': {
                    'latitude': destination.latitude,
                    'longitude': destination.longitude,
                  },
                },
              },
              if (points.length > 2)
                'intermediates': points
                    .skip(1)
                    .take(points.length - 2)
                    .map(
                      (point) => {
                        'location': {
                          'latLng': {
                            'latitude': point.latitude,
                            'longitude': point.longitude,
                          },
                        },
                      },
                    )
                    .toList(),
              'travelMode': 'DRIVE',
              'routingPreference': 'TRAFFIC_AWARE',
              'polylineQuality': 'HIGH_QUALITY',
            }),
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException catch (_) {
      lastError = 'Google Routes: request timed out';
      AppLogger.debug(lastError!);
      return null;
    } on http.ClientException catch (error) {
      lastError = 'Google Routes: $error';
      AppLogger.debug(lastError!);
      return null;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      // Every map draws its line from here, so make a rejected key visible
      // (e.g. 403 API_KEY_ANDROID_APP_BLOCKED after a package-name change).
      lastError =
          'Google Routes ${response.statusCode}: '
          '${_googleErrorMessage(response.body)}';
      AppLogger.debug(
        'Google Routes failed ${response.statusCode}: ${response.body}',
      );
      return null;
    }
    late Map<String, dynamic> json;
    try {
      json = jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      return null;
    }
    final routes = json['routes'];
    if (routes is! List || routes.isEmpty || routes.first is! Map) {
      lastError = 'Google Routes: no road route between these points';
      return null;
    }
    final route = Map<String, dynamic>.from(routes.first as Map);
    final polyline = route['polyline'];
    if (polyline is! Map) return null;
    final encoded = polyline['encodedPolyline'];
    if (encoded is! String || encoded.isEmpty) return null;
    return GoogleRouteResult(
      points: decodePolyline(encoded),
      distanceMeters: _asDouble(route['distanceMeters']),
      duration: _parseDuration(route['duration']),
    );
  }

  /// `error.status: error.message` from a Google error body, else the body.
  static String _googleErrorMessage(String body) {
    try {
      final error = (jsonDecode(body) as Map)['error'];
      if (error is Map) {
        return [
          error['status'],
          error['message'],
        ].whereType<Object>().join(': ');
      }
    } catch (_) {
      // Not JSON: fall through.
    }
    return body.length > 160 ? '${body.substring(0, 160)}…' : body;
  }

  static double? _asDouble(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');

  static Duration? _parseDuration(dynamic value) {
    final raw = value?.toString();
    if (raw == null || !raw.endsWith('s')) return null;
    final seconds = double.tryParse(raw.substring(0, raw.length - 1));
    if (seconds == null || seconds < 0) return null;
    return Duration(milliseconds: (seconds * 1000).round());
  }

  static List<LatLng> decodePolyline(String encoded) {
    final points = <LatLng>[];
    var index = 0;
    var latitude = 0;
    var longitude = 0;

    while (index < encoded.length) {
      final latitudeResult = _decodeValue(encoded, index);
      index = latitudeResult.nextIndex;
      latitude += latitudeResult.value;

      if (index >= encoded.length) break;
      final longitudeResult = _decodeValue(encoded, index);
      index = longitudeResult.nextIndex;
      longitude += longitudeResult.value;

      points.add(LatLng(latitude / 1e5, longitude / 1e5));
    }
    return points;
  }

  static ({int value, int nextIndex}) _decodeValue(
    String encoded,
    int startIndex,
  ) {
    var index = startIndex;
    var result = 0;
    var shift = 0;
    var byte = 0;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20 && index < encoded.length);
    final value = (result & 1) != 0 ? ~(result >> 1) : result >> 1;
    return (value: value, nextIndex: index);
  }
}
