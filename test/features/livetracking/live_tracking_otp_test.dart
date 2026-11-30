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

/// Trip 3 API: the pickup OTP is rejected until the driver is close
/// ([pickupRejections] times), then returned; the trip snapshot reports
/// [status] and, once in transit, the drop OTP.
class _TripApi extends ApiService {
  _TripApi({this.pickupRejections = 0, this.status = 'assigned'});

  int pickupRejections;
  String status;
  int pickupRequests = 0;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    if (!url.contains('/trips/3')) return {'status': true, 'data': {}};
    return {
      'status': true,
      'data': {
        'id': 3,
        'status': status,
        'uiStatus': status,
        'pickup': {'lat': 23.01, 'lng': 72.50},
        'drop': {'lat': 23.03, 'lng': 72.52},
        if (status == 'in_transit') 'deliveryOtp': '64280',
      },
    };
  }

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    if (url.contains('/trips/3/otp/pickup')) {
      pickupRequests++;
      if (pickupRejections > 0) {
        pickupRejections--;
        throw ApiException(
          statusCode: 422,
          message: 'Driver has not reached pickup yet',
        );
      }
      return {
        'status': true,
        'data': {'tripId': 3, 'otp': '12345'},
      };
    }
    return {'status': true, 'data': {}};
  }
}

class _OfflineSocket extends FindingDriverProvider {
  _OfflineSocket() : super(apiService: _TripApi());
  @override
  Future<bool> connect() async => false;
}

class _NoRoutes extends GoogleRoutesService {
  @override
  Future<GoogleRouteResult?> routeDetailsThrough({
    required List<LatLng> points,
  }) async => null;
}

const _order = ShipmentOrder(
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
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  Future<_OfflineSocket> pumpScreen(WidgetTester tester, _TripApi api) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final previousOnError = FlutterError.onError;
    // OTP behaviour only; test fonts overflow real layouts.
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('RenderFlex overflowed')) return;
      previousOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);
    final socket = _OfflineSocket();
    final orders = OrdersProvider(apiService: api);
    addTearDown(socket.dispose);
    addTearDown(orders.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FindingDriverProvider>.value(value: socket),
          ChangeNotifierProvider<OrdersProvider>.value(value: orders),
        ],
        child: MaterialApp(
          home: LiveTrackingScreen(order: _order, routesService: _NoRoutes()),
        ),
      ),
    );
    await _settle(tester);
    return socket;
  }

  String badge(WidgetTester tester, String key) => tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(Text),
        ),
      )
      .map((text) => text.data)
      .join(' ');

  testWidgets(
    'pickup OTP appears without leaving the screen when the first request '
    'is rejected',
    (tester) async {
      // Rejected on open and on the immediate first trip check.
      final api = _TripApi(pickupRejections: 2);
      await pumpScreen(tester, api);
      // Driver not close yet: no code.
      expect(badge(tester, 'live-tracking-pickup-otp'), contains('-----'));

      // The next 10 s trip check asks again and the code shows.
      await tester.pump(const Duration(seconds: 10));
      await _settle(tester);
      expect(api.pickupRequests, greaterThanOrEqualTo(3));
      expect(badge(tester, 'live-tracking-pickup-otp'), contains('12345'));

      // A known code is never re-requested (the driver's code stays).
      final requests = api.pickupRequests;
      await tester.pump(const Duration(seconds: 10));
      await _settle(tester);
      expect(api.pickupRequests, requests);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('In Transit: the badge switches to the drop OTP', (tester) async {
    final api = _TripApi(status: 'in_transit');
    await pumpScreen(tester, api);
    expect(
      find.byKey(const ValueKey('live-tracking-pickup-otp')),
      findsNothing,
    );
    // Tests run without easy_localization, so `.tr()` returns the key.
    expect(badge(tester, 'live-tracking-drop-otp'), contains('drop_otp_label'));
    expect(badge(tester, 'live-tracking-drop-otp'), contains('64280'));
    await tester.pumpWidget(const SizedBox());
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
