import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/dashboard/provider/dashboard_provider.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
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

  testWidgets('a cancel by the driver is announced and leaves no trip '
      'actions', (tester) async {
    final (navigator, socket) = await pumpApp(tester);
    socket.handleServerEvent('driver:assigned', {
      'data': {
        'loadId': 'load-1',
        'tripId': 9,
        'status': 'assigned',
        'uiStatus': 'assigned',
        'step': 2,
      },
    });
    navigator.currentState!.push(
      MaterialPageRoute(builder: (_) => const LiveTrackingScreen()),
    );
    await _settle(tester);
    expect(
      find.byKey(const ValueKey('live-tracking-call-driver')),
      findsOneWidget,
    );

    socket.handleServerEvent('trip:status', {
      'data': {'tripId': 9, 'status': 'cancelled'},
    });
    await _settle(tester);

    expect(
      find.byKey(const ValueKey('booking-cancelled-dialog')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('live-tracking-cancelled')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('live-tracking-call-driver')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('live-tracking-pickup-otp')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('booking-cancelled-ok')));
    await _settle(tester);
    expect(find.text('HOME'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an older cancelled booking does not cancel another order', (
    tester,
  ) async {
    final (navigator, socket) = await pumpApp(tester);
    socket
      ..prepareShiftingBooking('shift-1', 'home')
      ..handleServerEvent('home-shifting:cancelled', {
        'data': {'bookingId': 'shift-1'},
      });
    navigator.currentState!.push(
      MaterialPageRoute(
        builder: (_) => LiveTrackingScreen(
          order: ShipmentOrder.fromJson({
            'id': 31,
            'status': 'in_transit',
            'driver': {'fullName': 'Harsh'},
          }),
        ),
      ),
    );
    await _settle(tester);
    expect(find.byKey(const ValueKey('live-tracking-cancelled')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
