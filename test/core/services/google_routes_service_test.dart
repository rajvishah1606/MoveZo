import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movezo/core/services/google_places_service.dart';
import 'package:movezo/core/services/google_routes_service.dart';

void main() {
  test('decodes Google encoded route polyline', () {
    final points = GoogleRoutesService.decodePolyline(
      '_p~iF~ps|U_ulLnnqC_mqNvxq`@',
    );

    expect(points, hasLength(3));
    expect(points.first.latitude, closeTo(38.5, 0.00001));
    expect(points.first.longitude, closeTo(-120.2, 0.00001));
    expect(points.last.latitude, closeTo(43.252, 0.00001));
    expect(points.last.longitude, closeTo(-126.453, 0.00001));
  });

  test('identifies iOS Routes requests with the application bundle', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    late http.Request capturedRequest;
    final service = GoogleRoutesService(
      client: MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'routes': [
              {
                'polyline': {'encodedPolyline': '_p~iF~ps|U_ulLnnqC_mqNvxq`@'},
              },
            ],
          }),
          200,
        );
      }),
    );

    final points = await service.routeBetween(
      origin: const LatLng(23.0225, 72.5714),
      destination: const LatLng(19.076, 72.8777),
    );

    expect(
      capturedRequest.headers['X-Ios-Bundle-Identifier'],
      GooglePlacesService.iosBundleIdentifier,
    );
    expect(service.lastError, isNull);
    expect(points, hasLength(3));
  });

  test('sends ordered intermediate stops in a multi-stop route', () async {
    late Map<String, dynamic> requestBody;
    final service = GoogleRoutesService(
      client: MockClient((request) async {
        requestBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'routes': [
              {
                'polyline': {'encodedPolyline': '_p~iF~ps|U_ulLnnqC_mqNvxq`@'},
              },
            ],
          }),
          200,
        );
      }),
    );

    await service.routeThrough(
      points: const [
        LatLng(23.01, 72.50),
        LatLng(23.02, 72.51),
        LatLng(23.03, 72.52),
        LatLng(23.04, 72.53),
      ],
    );

    final intermediates = requestBody['intermediates'] as List<dynamic>;
    expect(intermediates, hasLength(2));
    expect(intermediates.first['location']['latLng']['latitude'], 23.02);
    expect(intermediates.last['location']['latLng']['longitude'], 72.52);
  });

  test('returns dynamic distance and duration with road geometry', () async {
    late http.Request capturedRequest;
    final service = GoogleRoutesService(
      client: MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode({
            'routes': [
              {
                'distanceMeters': 4460,
                'duration': '540s',
                'polyline': {'encodedPolyline': '_p~iF~ps|U_ulLnnqC_mqNvxq`@'},
              },
            ],
          }),
          200,
        );
      }),
    );

    final result = await service.routeDetailsThrough(
      points: const [LatLng(23.01, 72.50), LatLng(23.03, 72.52)],
    );

    expect(
      capturedRequest.headers['X-Goog-FieldMask'],
      contains('routes.distanceMeters,routes.duration'),
    );
    expect(result?.distanceKm, 4.46);
    expect(result?.duration, const Duration(minutes: 9));
    expect(result?.points, hasLength(3));
  });

  test('keeps the Google reason when the API key is rejected', () async {
    final service = GoogleRoutesService(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': {
              'code': 403,
              'status': 'PERMISSION_DENIED',
              'message': 'Requests from this Android client are blocked.',
            },
          }),
          403,
        ),
      ),
    );
    final points = await service.routeBetween(
      origin: const LatLng(23.0225, 72.5714),
      destination: const LatLng(23.03, 72.58),
    );
    expect(points, isEmpty);
    expect(
      service.lastError,
      'Google Routes 403: PERMISSION_DENIED: '
      'Requests from this Android client are blocked.',
    );
  });
}
