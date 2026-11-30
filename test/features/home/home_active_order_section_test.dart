import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/dashboard/provider/dashboard_provider.dart';
import 'package:movezo/features/home/widgets/home_active_order_section.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/widgets/active_tracking_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOrdersApi extends ApiService {
  _FakeOrdersApi(this.activeTrip);

  final Map<String, dynamic>? activeTrip;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    if (url == ApiEndpoints.activeTrip) {
      return {
        'data': activeTrip == null ? null : {'activeTrip': activeTrip},
      };
    }
    return {'data': <dynamic>[], 'meta': <String, dynamic>{}};
  }
}

Map<String, dynamic> _inTransitTrip() => {
  'id': 41,
  'bookingReference': 'ORD-41',
  'status': 'in_transit',
  'driver': {'fullName': 'Mahesh Y.', 'rating': 4.8, 'totalTrips': 240},
  'vehicle': {'vehicleClass': 'Pickup Truck'},
  'route': {
    'pickup': {'address': 'Ahmedabad Warehouse', 'lat': 23.02, 'lng': 72.57},
    'drop': {'address': 'Mumbai Delivery Hub', 'lat': 23.03, 'lng': 72.58},
  },
  'totalAmount': 1420,
  'createdAt': '2026-09-30T10:30:00.000Z',
};

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    // Real app fonts, so text widths match the device rather than the
    // default test font.
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in manifest) {
      final loader = FontLoader(family['family'] as String);
      for (final font in family['fonts'] as List) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
  });

  Future<(OrdersProvider, DashboardProvider)> pump(
    WidgetTester tester,
    Map<String, dynamic>? activeTrip,
  ) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final orders = OrdersProvider(apiService: _FakeOrdersApi(activeTrip));
    final dashboard = DashboardProvider();
    await orders.loadOrders();
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        startLocale: const Locale('en'),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: orders),
            ChangeNotifierProvider.value(value: dashboard),
          ],
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: const Scaffold(
                body: SingleChildScrollView(child: HomeActiveOrderSection()),
              ),
            ),
          ),
        ),
      ),
    );
    // Let EasyLocalization finish loading the real English strings.
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    expect(
      find.text('Active Orders'),
      activeTrip == null ? findsNothing : findsOneWidget,
    );
    return (orders, dashboard);
  }

  testWidgets('Home shows the active order with the My Orders card', (
    tester,
  ) async {
    final (orders, dashboard) = await pump(tester, _inTransitTrip());

    expect(orders.activeOrder, isNotNull);
    expect(find.byKey(const ValueKey('home-active-orders')), findsOneWidget);
    expect(find.byType(ActiveTrackingCard), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('home-active-orders-view-all')));
    expect(dashboard.currentIndex, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home hides Active Orders when there is no active order', (
    tester,
  ) async {
    await pump(tester, null);

    expect(find.byKey(const ValueKey('home-active-orders')), findsNothing);
    expect(find.byType(ActiveTrackingCard), findsNothing);
  });
}
