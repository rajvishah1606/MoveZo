import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/published_content.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/support/model/support_catalog.dart';
import 'package:movezo/features/support/model/support_ticket.dart';
import 'package:movezo/features/support/provider/support_ticket_provider.dart';
import 'package:movezo/features/support/screens/raise_query_screen.dart';
import 'package:movezo/features/support/screens/support_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _order = ShipmentOrder(
  id: 'MVZ-1289',
  tripId: 1289,
  driverName: 'Driver',
  driverAvatar: '',
  rating: 4.5,
  totalTrips: 10,
  vehicleInfoKey: 'mini_truck',
  status: OrderStatus.inTransit,
  pickupLocationKey: 'Navrangpura',
  dropoffLocationKey: 'Airport',
  timestamp: '27 Oct 2026',
);

class _Orders extends OrdersProvider {
  @override
  ShipmentOrder? get activeOrder => _order;

  @override
  Future<void> loadOrders({bool refresh = false}) async {}
}

/// Active order without a trip ID ("Trip" placeholder); history arrives only
/// after [loadOrders].
class _OrdersNeedingLoad extends OrdersProvider {
  var loads = 0;
  var _loaded = false;

  @override
  ShipmentOrder? get activeOrder => const ShipmentOrder(
    id: 'Trip',
    driverName: '',
    driverAvatar: '',
    rating: 0,
    totalTrips: 0,
    vehicleInfoKey: '',
    status: OrderStatus.inTransit,
    pickupLocationKey: '',
    dropoffLocationKey: '',
    timestamp: '',
  );

  @override
  List<ShipmentOrder> get history => _loaded ? const [_order] : const [];

  @override
  Future<void> loadOrders({bool refresh = false}) async {
    loads++;
    _loaded = true;
    notifyListeners();
  }
}

class _Tickets extends SupportTicketProvider {
  final submissions = <Map<String, Object?>>[];

  @override
  SupportTicket? get lastCreated => SupportTicket(
    id: 'c9b2d095-35b8-42ad-9741-62302283c3c4',
    status: SupportTicketStatus.open,
    createdAt: DateTime(2026, 11, 21, 8),
  );

  @override
  int? get firstResponseSlaHours => 4;

  @override
  Future<bool> create({
    required String category,
    required String issueType,
    required String description,
    String? orderReference,
    List<XFile> files = const [],
  }) async {
    submissions.add({
      'category': category,
      'issueType': issueType,
      'orderReference': orderReference,
      'description': description,
      'files': files.length,
    });
    return true;
  }
}

Widget _app(Widget home, {OrdersProvider? orders}) => EasyLocalization(
  supportedLocales: const [Locale('en')],
  path: 'assets/translations',
  fallbackLocale: const Locale('en'),
  child: ChangeNotifierProvider<OrdersProvider>(
    create: (_) => orders ?? _Orders(),
    child: MaterialApp(home: home),
  ),
);

class _ContentApi extends ApiService {
  _ContentApi(this.response);
  final dynamic response;
  String? url;
  bool? auth;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    this.url = url;
    auth = requiresAuth;
    return response;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  void useIphoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('Support tab shows every category and opens its issues', (
    tester,
  ) async {
    useIphoneSize(tester);
    await tester.pumpWidget(_app(const SupportScreen()));
    await tester.pumpAndSettle();

    for (final category in supportCategories) {
      expect(
        find.byKey(ValueKey('support-category-${category.id}')),
        findsOneWidget,
      );
    }

    await tester.tap(find.byKey(const ValueKey('support-category-bookings')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('support-issue-cancel_booking')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  test('helpAndSupport reads the public endpoint', () async {
    final api = _ContentApi({
      'status': true,
      'data': [
        {'id': 1, 'title': 'Contact Support', 'content': 'Call us.'},
      ],
      'meta': {'total': 1},
    });

    final items = await PublishedContentApi(apiService: api).helpAndSupport();

    expect(api.url, ApiEndpoints.helpAndSupport);
    expect(api.auth, isFalse);
    expect(items.single.title, 'Contact Support');
  });

  testWidgets('search lists matching issues instead of categories', (
    tester,
  ) async {
    useIphoneSize(tester);
    await tester.pumpWidget(_app(const SupportScreen()));
    await tester.pumpAndSettle();

    // Untranslated in tests, so search by the key text itself.
    await tester.enterText(
      find.byKey(const ValueKey('support-search')),
      'refund',
    );
    await tester.pumpAndSettle();

    expect(find.text('support_issue_refund_status'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('support-category-bookings')),
      findsNothing,
    );
  });

  testWidgets('Raise Query requires a description, then creates a ticket', (
    tester,
  ) async {
    useIphoneSize(tester);
    final tickets = _Tickets();
    final category = supportCategories.first;
    final issue = category.issues.firstWhere((i) => i.id == 'wrong_price');
    await tester.pumpWidget(
      _app(
        RaiseQueryScreen(category: category, issue: issue, provider: tickets),
      ),
    );
    await tester.pumpAndSettle();

    // The active order is attached automatically.
    expect(find.text('MVZ-1289'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('support-submit')));
    await tester.pumpAndSettle();
    expect(find.text('describe_issue_validation'), findsOneWidget);
    expect(tickets.submissions, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('support-description')),
      'Charged twice for loading',
    );
    await tester.tap(find.byKey(const ValueKey('support-submit')));
    await tester.pumpAndSettle();

    expect(tickets.submissions.single, {
      'category': 'bookings_orders',
      'issueType': 'wrong_price',
      'orderReference': 'MVZ-1289',
      'description': 'Charged twice for loading',
      'files': 0,
    });

    // Request Submitted shows the ticket ID and the 4-hour SLA.
    expect(find.text('c9b2d095-35b8-42ad-9741-62302283c3c4'), findsOneWidget);
    expect(find.byKey(const ValueKey('support-track-request')), findsOneWidget);
    expect(find.byKey(const ValueKey('support-back-home')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an order without a trip ID is not preselected; picker loads', (
    tester,
  ) async {
    useIphoneSize(tester);
    final orders = _OrdersNeedingLoad();
    final category = supportCategories.first;
    await tester.pumpWidget(
      _app(
        RaiseQueryScreen(
          category: category,
          issue: category.issues.first,
          provider: _Tickets(),
        ),
        orders: orders,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Trip'), findsNothing);
    expect(find.text('support_order_hint'), findsOneWidget);
    expect(orders.loads, 1);

    await tester.tap(find.byKey(const ValueKey('support-order')));
    await tester.pumpAndSettle();

    // Full-width sheet listing the loaded booking.
    final option = find.byKey(const ValueKey('support-order-1289'));
    expect(option, findsOneWidget);
    expect(tester.getSize(option).width, greaterThan(300));

    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(find.text('MVZ-1289'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
