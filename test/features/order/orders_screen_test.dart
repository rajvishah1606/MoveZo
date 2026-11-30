import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/screens/orders_screen.dart';
import 'package:movezo/features/order/widgets/active_tracking_card.dart';
import 'package:movezo/features/order/widgets/completed_invoice_card.dart';
import 'package:movezo/features/order/widgets/order_card_parts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOrdersApi extends ApiService {
  _FakeOrdersApi({this.active, this.history = const []});

  final Map<String, dynamic>? active;
  final List<Map<String, dynamic>> history;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    if (url == ApiEndpoints.activeTrip) {
      return {
        'data': active == null ? null : {'activeTrip': active},
      };
    }
    return {
      'data': history,
      'meta': {'page': 1, 'pageCount': 1},
    };
  }
}

const _route = {
  'pickup': {'address': 'Ahmedabad Warehouse'},
  'drop': {'address': 'Mumbai Delivery Hub'},
};

Map<String, dynamic> _assigned() => {
  'id': 41,
  'bookingReference': 'ORD-458921',
  'status': 'driver_assigned',
  'driver': {
    'fullName': 'mahesh y.',
    'rating': 4.8,
    'totalTrips': 240,
    'phone': '+919876543210',
  },
  'vehicle': {'vehicleClass': 'pickup'},
  'route': _route,
  'eta': '02:15 PM',
  'timeLeft': '1h 45m left',
  'distanceLeft': 2,
  'totalAmount': 1420,
  'createdAt': DateTime.now().toUtc().toIso8601String(),
};

Map<String, dynamic> _scheduled() => {
  'id': 42,
  'bookingReference': 'BKG-458921',
  'status': 'scheduled',
  'vehicle': {'vehicleClass': 'pickup'},
  'route': _route,
  'eta': '02:15 PM',
  'totalAmount': 1420,
  'scheduledAt': DateTime.now().toUtc().toIso8601String(),
};

Map<String, dynamic> _delivered(int id) => {
  'id': id,
  'bookingReference': 'ORD-$id',
  'status': 'completed',
  'driver': {'fullName': 'Mahesh Y.', 'rating': 4.8, 'totalTrips': 240},
  'vehicle': {'vehicleClass': 'pickup'},
  'route': _route,
  'totalAmount': 125000,
  'completedAt': '2026-09-30T10:30:00.000Z',
};

Map<String, dynamic> _cancelled() => {
  'id': 50,
  'bookingReference': 'ORD-50',
  'status': 'cancelled',
  'route': _route,
  'totalAmount': 300,
};

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    // Real app fonts so layout widths match the device.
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

  Future<void> pump(WidgetTester tester, OrdersProvider orders) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        startLocale: const Locale('en'),
        child: ChangeNotifierProvider.value(
          value: orders,
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: RepaintBoundary(
                key: const ValueKey('shot'),
                child: const OrdersScreen(),
              ),
            ),
          ),
        ),
      ),
    );
    // Wait for EasyLocalization to load the real strings and show the screen.
    for (var i = 0; i < 30 && find.text('Shipments').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
  }

  Future<OrdersProvider> loaded() async {
    final orders = OrdersProvider(
      apiService: _FakeOrdersApi(
        active: _assigned(),
        history: [_scheduled(), _delivered(43), _cancelled()],
      ),
    );
    await orders.loadOrders();
    return orders;
  }

  testWidgets('orders sit in one panel with Shipments / Bidding / Cancelled '
      'tabs and design rows', (tester) async {
    await pump(tester, await loaded());

    expect(find.text('Shipments'), findsOneWidget);
    expect(find.text('Bidding'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);

    // Shipments: everything except cancelled, as flat (unframed) rows.
    expect(find.byType(ActiveTrackingCard), findsNWidgets(2));
    expect(find.byType(CompletedInvoiceCard), findsOneWidget);
    for (final card in tester.widgetList<ActiveTrackingCard>(
      find.byType(ActiveTrackingCard),
    )) {
      expect(card.framed, isFalse);
    }
    expect(find.text('ORD-50'), findsNothing);

    // Optional screenshot for design review: OUT=/path/orders.png
    final out = Platform.environment['OUT'];
    if (out != null) {
      await tester.runAsync(() async {
        final boundary =
            tester.renderObject(find.byKey(const ValueKey('shot')))
                as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File(out).writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    Finder card(String id) => find.ancestor(
      of: find.text(id),
      matching: find.byType(ActiveTrackingCard),
    );
    List<String?> texts(String id) => tester
        .widgetList<Text>(
          find.descendant(of: card(id), matching: find.byType(Text)),
        )
        .map((t) => t.data)
        .toList();
    bool hasKey(String id, String key) => find
        .descendant(of: card(id), matching: find.byKey(ValueKey(key)))
        .evaluate()
        .isNotEmpty;

    final assigned = texts('ORD-458921');
    expect(
      assigned,
      containsAll(['Mahesh Y.', '(240 Trips)', 'Driver Assigned']),
    );
    expect(assigned.any((t) => t!.startsWith('Today • ')), isTrue);
    expect(hasKey('ORD-458921', 'order-card-call'), isTrue);
    expect(hasKey('ORD-458921', 'order-card-chat'), isTrue);
    // Dashed line joins the pickup and drop dots.
    expect(hasKey('ORD-458921', 'order-card-route-connector'), isTrue);

    final scheduled = texts('BKG-458921');
    expect(scheduled, containsAll(['Not Assigned Yet', 'Scheduled', '₹1,420']));
    expect(hasKey('BKG-458921', 'order-card-unassigned'), isTrue);
    expect(hasKey('BKG-458921', 'order-card-call'), isFalse);

    // Delivered row: Indian digit grouping.
    expect(find.text('₹1,25,000'), findsOneWidget);
    expect(find.text('Delivered'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('orders-tab-cancelled')));
    await tester.pump();
    expect(find.text('ORD-50'), findsOneWidget);
    expect(find.text('ORD-458921'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('orders-tab-bidding')));
    await tester.pump();
    expect(find.text('No bids yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('tracker step follows the backend status', () {
    ShipmentOrder order(String status) =>
        ShipmentOrder.fromJson({'id': 1, 'status': status}, isActive: true);
    expect(order('scheduled').step, 1);
    expect(order('searching_driver').step, 1);
    expect(order('driver_assigned').step, 2);
    expect(order('at_pickup').step, 2);
    expect(order('in_transit').step, 3);
    expect(order('completed').step, 4);
  });

  test('time label says Today / Yesterday, else the date', () {
    final now = DateTime(2026, 11, 21, 18);
    ShipmentOrder at(DateTime time) => ShipmentOrder(
      id: 'x',
      driverName: '',
      driverAvatar: '',
      rating: 0,
      totalTrips: 0,
      vehicleInfoKey: '',
      status: OrderStatus.delivered,
      pickupLocationKey: '',
      dropoffLocationKey: '',
      timestamp: 'fallback',
      time: time,
    );
    expect(
      orderTimeLabel(at(DateTime(2026, 11, 21, 15, 45)), now: now),
      'Today • 03:45 PM',
    );
    expect(
      orderTimeLabel(at(DateTime(2026, 11, 20, 9, 5)), now: now),
      'Yesterday • 09:05 AM',
    );
    expect(
      orderTimeLabel(at(DateTime(2026, 9, 30, 9, 5)), now: now),
      '30 Sep 2026 • 09:05 AM',
    );
  });
}
