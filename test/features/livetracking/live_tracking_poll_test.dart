import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/google_routes_service.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/livetracking/screens/live_tracking_screen.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `GET /trips/3` as the server returns it while the driver heads to pickup.
class _TripApi extends ApiService {
  final gets = <String>[];

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    gets.add(url);
    if (url.contains('/trips/3')) {
      return {
        'status': true,
        'data': {
          'id': 3,
          'status': 'assigned',
          'uiStatus': 'assigned',
          'pickup': {'lat': 23.01, 'lng': 72.50, 'address': 'Pickup'},
          'drop': {'lat': 23.03, 'lng': 72.52, 'address': 'Drop'},
          'location': {'latitude': 23.00, 'longitude': 72.48, 'heading': 45},
          'etaMinutes': 6,
        },
      };
    }
    return {'status': true, 'data': {}};
  }

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async => {'status': true, 'data': {}};
}

class _OfflineSocket extends FindingDriverProvider {
  _OfflineSocket() : super(apiService: _TripApi());
  @override
  Future<bool> connect() async => false;
}

class _RoadRoutes extends GoogleRoutesService {
  final requests = <List<LatLng>>[];

  @override
  Future<GoogleRouteResult?> routeDetailsThrough({
    required List<LatLng> points,
  }) async {
    requests.add(points);
    return GoogleRouteResult(
      points: [points.first, LatLng(points.first.latitude, 72.5), points.last],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('polls the trip API for the driver location without a socket', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final previousOnError = FlutterError.onError;
    // Navigation/map test only; test fonts overflow real layouts.
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('RenderFlex overflowed')) return;
      previousOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);

    final api = _TripApi();
    final socket = _OfflineSocket();
    final orders = OrdersProvider(apiService: api);
    final routes = _RoadRoutes();
    addTearDown(socket.dispose);
    addTearDown(orders.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FindingDriverProvider>.value(value: socket),
          ChangeNotifierProvider<OrdersProvider>.value(value: orders),
        ],
        child: MaterialApp(
          home: LiveTrackingScreen(
            routesService: routes,
            order: const ShipmentOrder(
              id: 'ORD-65',
              tripId: 3,
              driverName: 'Suresh',
              driverAvatar: '',
              rating: 0,
              totalTrips: 0,
              vehicleInfoKey: 'Scooter',
              status: OrderStatus.inTransit,
              rawStatus: 'assigned',
              pickupLocationKey: 'Pickup',
              dropoffLocationKey: 'Drop',
              timestamp: '',
              pickupLatitude: 23.01,
              pickupLongitude: 72.50,
              dropLatitude: 23.03,
              dropLongitude: 72.52,
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(api.gets.where((url) => url.contains('/trips/3')), isNotEmpty);
    expect(socket.driverLatitude, 23.00);
    expect(socket.bookingStage, CustomerBookingStage.assigned);

    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    final driver = map.markers.firstWhere(
      (marker) => marker.markerId == const MarkerId('driver'),
    );
    expect(driver.position, const LatLng(23.00, 72.48));
    // The bike badge is round and upright, so the marker is not rotated.
    expect(driver.rotation, 0);
    // Before pickup: driver → pickup along the road.
    // Before pickup: driver → pickup along the road, plus pickup → drop.
    expect(
      routes.requests,
      contains(equals(const [LatLng(23.00, 72.48), LatLng(23.01, 72.50)])),
    );
    expect(
      map.polylines.map((line) => line.polylineId.value),
      containsAll(['route', 'driver-leg']),
    );

    // Unmount so the 10 s poll timer is cancelled.
    await tester.pumpWidget(const SizedBox());
  });
}
