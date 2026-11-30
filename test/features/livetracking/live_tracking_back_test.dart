import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/dashboard/provider/dashboard_provider.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/finding_driver/screens/finding_driver_screen.dart';
import 'package:movezo/features/livetracking/screens/live_tracking_screen.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api extends ApiService {
  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async => {
    'status': true,
    'data': {},
  };

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async => {'status': true, 'data': {}};
}

class _OfflineSocket extends FindingDriverProvider {
  _OfflineSocket() : super(apiService: _Api());
  @override
  Future<bool> connect() async => false;
}

final _estimate = PricingEstimateResponse.fromApi({
  'data': {
    'estimateId': 'e',
    'currency': 'INR',
    'route': {
      'pickup': {'address': 'A', 'pin': '1', 'lat': 23, 'lng': 72},
      'drop': {'address': 'B', 'pin': '2', 'lat': 24, 'lng': 73},
    },
    'options': {},
    'vehicles': [],
  },
});

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  Future<(GlobalKey<NavigatorState>, _OfflineSocket)> pumpApp(
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // These tests check navigation only. Test fonts and untranslated keys are
    // wider than real text, so layout overflow is not meaningful here.
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('RenderFlex overflowed')) {
        return;
      }
      previousOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);
    final socket = _OfflineSocket()
      ..prepareBooking(_estimate, vehicleClass: 'pickup_8ft')
      ..setLoadId('load-1');
    addTearDown(socket.dispose);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<FindingDriverProvider>.value(value: socket),
            ChangeNotifierProvider(create: (_) => DashboardProvider()),
            ChangeNotifierProvider(
              create: (_) => OrdersProvider(apiService: _Api()),
            ),
          ],
          child: MaterialApp(
            navigatorKey: navigator,
            home: const Scaffold(body: Text('HOME')),
          ),
        ),
      ),
    );
    return (navigator, socket);
  }

  testWidgets(
    'system back after the driver accepts goes Home, never closes the app',
    (tester) async {
      final (navigator, socket) = await pumpApp(tester);
      navigator.currentState!.push(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('VEHICLE SELECTION')),
        ),
      );
      await tester.pumpAndSettle();
      navigator.currentState!.push(
        MaterialPageRoute(builder: (_) => const FindingDriverScreen()),
      );
      await _settle(tester);

      socket.handleServerEvent('driver:assigned', {
        'data': {
          'loadId': 'load-1',
          'tripId': 9,
          'status': 'assigned',
          'uiStatus': 'assigned',
          'step': 2,
          'driver': {'id': 1, 'fullName': 'Bharat Soni'},
          'vehicle': {'id': 8, 'vehicleClass': 'pickup_8ft'},
        },
      });
      await _settle(tester);
      expect(find.byType(LiveTrackingScreen), findsOneWidget);

      // Android back: Flutter must handle it (true), not hand it to the OS.
      final handled = await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(handled, isTrue);
      expect(find.byType(LiveTrackingScreen), findsNothing);
      expect(find.text('VEHICLE SELECTION'), findsNothing);
      expect(find.text('HOME'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Live Tracking opened from My Orders goes back to the list', (
    tester,
  ) async {
    final (navigator, _) = await pumpApp(tester);
    navigator.currentState!.push(
      MaterialPageRoute(
        builder: (_) => const Scaffold(body: Text('MY ORDERS')),
      ),
    );
    await tester.pumpAndSettle();
    navigator.currentState!.push(
      MaterialPageRoute(
        builder: (_) => const LiveTrackingScreen(
          order: ShipmentOrder(
            tripId: 9,
            id: 'TRIP-9',
            driverName: 'Bharat Soni',
            driverAvatar: '',
            rating: 0,
            totalTrips: 0,
            vehicleInfoKey: 'Scooter',
            status: OrderStatus.inTransit,
            pickupLocationKey: 'A',
            dropoffLocationKey: 'B',
            timestamp: '',
          ),
        ),
      ),
    );
    await _settle(tester);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await _settle(tester);
    expect(find.byType(LiveTrackingScreen), findsNothing);
    expect(find.text('MY ORDERS'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
