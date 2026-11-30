import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movezo/core/services/google_routes_service.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/screens/finding_driver_screen.dart';

class _FakeRoutesService extends GoogleRoutesService {
  _FakeRoutesService(this.response);

  final GoogleRouteResult response;
  List<LatLng>? requestedWaypoints;

  @override
  Future<GoogleRouteResult?> routeDetailsThrough({
    required List<LatLng> points,
  }) async {
    requestedWaypoints = points;
    return response;
  }
}

void main() {
  testWidgets('Finding Driver renders Google road points through every stop', (
    tester,
  ) async {
    const roadPoints = [
      LatLng(23.01, 72.50),
      LatLng(23.015, 72.505),
      LatLng(23.02, 72.51),
      LatLng(23.025, 72.515),
      LatLng(23.03, 72.52),
    ];
    final routesService = _FakeRoutesService(
      const GoogleRouteResult(
        points: roadPoints,
        distanceMeters: 4460,
        duration: Duration(minutes: 9),
      ),
    );
    GoogleRouteResult? resolvedRoute;
    const route = PricingRoute(
      pickup: PricingLocation(
        address: 'Pickup',
        pin: '380001',
        lat: 23.01,
        lng: 72.50,
      ),
      stops: [
        PricingLocation(address: 'Stop', pin: '380002', lat: 23.02, lng: 72.51),
      ],
      drop: PricingLocation(
        address: 'Drop',
        pin: '380003',
        lat: 23.03,
        lng: 72.52,
      ),
      estimatedDistanceKm: 5,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapViewWidget(
            route: route,
            routesService: routesService,
            onRouteResolved: (result) => resolvedRoute = result,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(routesService.requestedWaypoints, const [
      LatLng(23.01, 72.50),
      LatLng(23.02, 72.51),
      LatLng(23.03, 72.52),
    ]);
    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(map.polylines.single.points, roadPoints);
    expect(resolvedRoute?.distanceKm, 4.46);
    expect(resolvedRoute?.duration, const Duration(minutes: 9));
  });
}
