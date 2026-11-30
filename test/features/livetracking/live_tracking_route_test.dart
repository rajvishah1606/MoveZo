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

class _Api extends ApiService {
  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async => {
    'data': {},
  };

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async => {'data': {}};
}

class _OfflineSocket extends FindingDriverProvider {
  _OfflineSocket() : super(apiService: _Api());

  @override
  Future<bool> connect() async => false;
}

/// Google returns no road (e.g. the API key is rejected).
class _Routes extends GoogleRoutesService {
  final requests = <List<LatLng>>[];

  int get calls => requests.length;

  @override
  Future<GoogleRouteResult?> routeDetailsThrough({
    required List<LatLng> points,
  }) async {
    requests.add(points);
    return null;
  }
}

/// A road for [from] → [to] with one bend, as Google would return.
GoogleRouteResult _road(LatLng from, LatLng to) => GoogleRouteResult(
  points: [from, LatLng(from.latitude, to.longitude), to],
  distanceMeters: 2500,
  duration: const Duration(minutes: 6),
);

class _RoadRoutes extends _Routes {
  @override
  Future<GoogleRouteResult?> routeDetailsThrough({
    required List<LatLng> points,
  }) async {
    requests.add(points);
    return _road(points.first, points.last);
  }
}

const _pickup = LatLng(23.01, 72.50);
const _drop = LatLng(23.03, 72.52);
const _driver = LatLng(23.00, 72.48);

const _order = ShipmentOrder(
  id: 'MZ-1',
  tripId: 9,
  driverName: 'Ravi',
  driverAvatar: '',
  rating: 0,
  totalTrips: 0,
  vehicleInfoKey: 'Truck',
  status: OrderStatus.inTransit,
  pickupLocationKey: 'Pickup',
  dropoffLocationKey: 'Drop',
  timestamp: '',
  pickupLatitude: 23.01,
  pickupLongitude: 72.50,
  dropLatitude: 23.03,
  dropLongitude: 72.52,
);

/// The same order already picked up (opened from My Orders, no socket stage).
const _inTransitOrder = ShipmentOrder(
  id: 'MZ-1',
  tripId: 9,
  driverName: 'Ravi',
  driverAvatar: '',
  rating: 0,
  totalTrips: 0,
  vehicleInfoKey: 'Truck',
  status: OrderStatus.inTransit,
  rawStatus: 'in_transit',
  pickupLocationKey: 'Pickup',
  dropoffLocationKey: 'Drop',
  timestamp: '',
  pickupLatitude: 23.01,
  pickupLongitude: 72.50,
  dropLatitude: 23.03,
  dropLongitude: 72.52,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  Future<_OfflineSocket> pumpTracking(
    WidgetTester tester,
    _Routes routes, {
    ShipmentOrder order = _order,
    void Function(_OfflineSocket socket)? setUp,
  }) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // This test checks only the map line. Test fonts and untranslated keys
    // are wider than real text, so layout overflow is not meaningful here.
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('RenderFlex overflowed')) {
        return;
      }
      previousOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);
    final socket = _OfflineSocket();
    final orders = OrdersProvider(apiService: _Api());
    addTearDown(socket.dispose);
    addTearDown(orders.dispose);
    setUp?.call(socket);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FindingDriverProvider>.value(value: socket),
          ChangeNotifierProvider<OrdersProvider>.value(value: orders),
        ],
        child: MaterialApp(
          home: LiveTrackingScreen(order: order, routesService: routes),
        ),
      ),
    );
    await _settle(tester);
    return socket;
  }

  Polyline? line(WidgetTester tester, String id) {
    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    for (final polyline in map.polylines) {
      if (polyline.polylineId == PolylineId(id)) return polyline;
    }
    return null;
  }

  void assigned(FindingDriverProvider socket) =>
      socket.handleServerEvent('driver:assigned', {
        'data': {
          'tripId': 9,
          'status': 'assigned',
          'uiStatus': 'assigned',
          'step': 2,
          'driver': {'id': 1, 'fullName': 'Ravi'},
          'vehicle': {'id': 8, 'vehicleClass': 'pickup_8ft'},
        },
      });

  void driverAt(FindingDriverProvider socket, LatLng position) =>
      socket.handleServerEvent('trip:location', {
        'data': {
          'tripId': 9,
          'latitude': position.latitude,
          'longitude': position.longitude,
        },
      });

  final waitingChip = find.byKey(
    const ValueKey('live-tracking-driver-location-chip'),
  );

  testWidgets('In Transit: road route pickup → drop', (tester) async {
    final routes = _RoadRoutes();
    await pumpTracking(tester, routes, order: _inTransitOrder);
    expect(routes.requests, [
      const [_pickup, _drop],
    ]);
    expect(line(tester, 'route')!.points, _road(_pickup, _drop).points);
    expect(line(tester, 'driver-leg'), isNull);
  });

  testWidgets('never draws a straight line, and does not re-ask Google on '
      'every rebuild', (tester) async {
    final routes = _Routes();
    final socket = await pumpTracking(tester, routes, order: _inTransitOrder);
    // Rebuilds (e.g. socket updates) must not trigger new requests.
    for (var i = 0; i < 5; i++) {
      socket.handleServerEvent('eta:update', {
        'data': {'tripId': 9, 'etaMinutes': i},
      });
      await _settle(tester);
    }
    expect(routes.calls, 1);
    expect(line(tester, 'route'), isNull);
  });

  testWidgets('before pickup: source → destination AND driver → pickup', (
    tester,
  ) async {
    final routes = _RoadRoutes();
    await pumpTracking(
      tester,
      routes,
      setUp: (socket) {
        assigned(socket);
        driverAt(socket, _driver);
      },
    );
    expect(
      routes.requests,
      containsAll([
        const [_pickup, _drop],
        const [_driver, _pickup],
      ]),
    );
    expect(line(tester, 'route')!.points, _road(_pickup, _drop).points);
    final leg = line(tester, 'driver-leg')!;
    expect(leg.points, _road(_driver, _pickup).points);
    expect(leg.patterns, isNotEmpty, reason: 'driver leg is dashed');
    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(
      map.markers.any((marker) => marker.markerId == const MarkerId('driver')),
      isTrue,
    );
    expect(waitingChip, findsNothing);
  });

  testWidgets('before pickup without a driver location: route shown, '
      '"waiting" chip until the first ping', (tester) async {
    final routes = _RoadRoutes();
    final socket = await pumpTracking(tester, routes, setUp: assigned);
    expect(routes.requests, [
      const [_pickup, _drop],
    ]);
    expect(line(tester, 'route'), isNotNull);
    expect(line(tester, 'driver-leg'), isNull);
    expect(waitingChip, findsOneWidget);

    // The first driver location adds the driver → pickup leg.
    driverAt(socket, _driver);
    await _settle(tester);
    expect(routes.requests.last, const [_driver, _pickup]);
    expect(line(tester, 'driver-leg'), isNotNull);
    expect(waitingChip, findsNothing);
  });

  testWidgets('distance shows the trip total, then counts down', (
    tester,
  ) async {
    final socket = await pumpTracking(
      tester,
      _RoadRoutes(),
      order: _inTransitOrder,
    );
    expect(find.text('2.5 KM'), findsOneWidget);

    driverAt(socket, _pickup);
    await _settle(tester);
    final atStart = socket.distanceLeft;
    final minutesAtStart = socket.etaMinutes!;
    driverAt(socket, const LatLng(23.02, 72.52));
    await _settle(tester);
    expect(socket.distanceLeft, isNot(atStart));
    expect(socket.etaMinutes, lessThan(minutesAtStart));
  });

  testWidgets('In Transit removes the driver leg and keeps the route', (
    tester,
  ) async {
    final routes = _RoadRoutes();
    final socket = await pumpTracking(
      tester,
      routes,
      setUp: (socket) {
        assigned(socket);
        driverAt(socket, _driver);
      },
    );
    socket.handleServerEvent('trip:status', {
      'data': {
        'tripId': 9,
        'status': 'in_transit',
        'uiStatus': 'in_transit',
        'step': 3,
      },
    });
    await _settle(tester);
    expect(line(tester, 'driver-leg'), isNull);
    expect(line(tester, 'route')!.points, _road(_pickup, _drop).points);
  });

  testWidgets('small driver moves do not re-request the driver leg', (
    tester,
  ) async {
    final routes = _RoadRoutes();
    final socket = await pumpTracking(
      tester,
      routes,
      setUp: (socket) {
        assigned(socket);
        driverAt(socket, _driver);
      },
    );
    final legRequests = routes.requests
        .where((points) => points.first == _driver)
        .length;
    // ~11 m away: below the 75 m re-route threshold.
    driverAt(socket, const LatLng(23.0001, 72.4800));
    await _settle(tester);
    expect(
      routes.requests.where((points) => points.last == _pickup).length,
      legRequests,
    );
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
