import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:movezo/features/fare%20estimation/model/pricing_estimate_request.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/finding_driver/screens/finding_driver_screen.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/rebook/booking_memory.dart';
import 'package:movezo/features/order/rebook/rebook_details.dart';
import 'package:movezo/features/order/rebook/rebook_flow.dart';
import 'package:movezo/features/order/screens/completed_trip_details_screen.dart';
import 'package:movezo/features/order/widgets/completed_invoice_card.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _trip = <String, dynamic>{
  'id': 9,
  'status': 'cancelled',
  'loadId': 'load-old',
  'pickup': {'lat': 23.01, 'lng': 72.52, 'address': 'Titanium'},
  'drop': {'lat': 23.04, 'lng': 72.51, 'address': 'Thaltej'},
  'vehicle': {'vehicleClass': 'pickup_8ft'},
  'contacts': {
    'drop': {'available': true, 'name': 'Asha', 'phone': '9876543210'},
  },
};

const _load = <String, dynamic>{
  'goods': {'type': 'furniture', 'weightKg': 500},
  'loaderCount': 1,
};

class _Api extends ApiService {
  _Api({this.load = _load});

  final Map<String, dynamic> load;
  final List<String> calls = [];
  Map<String, String>? priced;
  Map<String, dynamic>? booked;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    calls.add(url);
    if (url == ApiEndpoints.tripDetails(9)) return {'data': _trip};
    return {'data': load};
  }

  @override
  Future<dynamic> multipartPost(
    String url, {
    required Map<String, String> fields,
    Map<String, String> files = const {},
    Map<String, List<String>> fileArrays = const {},
    bool requiresAuth = false,
    void Function(int sentBytes, int totalBytes)? onSendProgress,
  }) async {
    calls.add(url);
    priced = fields;
    return {
      'data': {
        'estimateId': 'est-new',
        'route': {
          'pickup': {'address': 'Titanium', 'lat': 23.01, 'lng': 72.52},
          'drop': {'address': 'Thaltej', 'lat': 23.04, 'lng': 72.51},
          'estimatedDistanceKm': 4,
        },
        'options': {},
        'vehicles': [
          {
            'estimateId': 'est-new',
            'vehicleClass': 'pickup_8ft',
            'total': 640,
            'savings': {},
            'breakdown': {},
          },
        ],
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
    calls.add(url);
    booked = body;
    return {
      'data': {'loadId': 'load-new'},
    };
  }

  @override
  Future<Uint8List> getBytes(
    String url, {
    bool requiresAuth = false,
    String accept = 'application/pdf',
  }) async => Uint8List(0);
}

class _Tracking extends FindingDriverProvider {
  _Tracking({this.online = true});
  final bool online;

  @override
  Future<bool> connect() async => online;
}

final _order = ShipmentOrder.fromJson(_trip);

PricingEstimateRequest _request() => PricingEstimateRequest(
  vehicleClass: 'pickup_8ft',
  distanceKm: 4,
  pickup: const PricingPoint(
    address: 'Titanium',
    pin: '380015',
    lat: 23.01,
    lng: 72.52,
  ),
  drop: const PricingPoint(
    address: 'Thaltej',
    pin: '380054',
    lat: 23.04,
    lng: 72.51,
  ),
  scheduledAt: DateTime(2026, 11, 20),
  weightKg: 750,
  goodsType: 'electronics',
  fragileItems: true,
  ecoDelivery: false,
  smartReturnSaver: false,
  pickupFlexibilityHours: 2,
  capacityShare: false,
  loaderCount: 2,
  protectShipment: false,
  termsAccepted: true,
  toll: 0,
  flexibleReturn: false,
  note: 'Handle with care',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('collects the details from the cancelled trip and its load', () async {
    final details = await loadRebookDetails(_order, apiService: _Api());
    expect(details.isComplete, isTrue);
    expect(details.goodsType, 'furniture');
    expect(details.weightKg, 500);
    expect(details.loaderCount, 1);
    expect(details.vehicleClass, 'pickup_8ft');
    expect(details.receiverName, 'Asha');
    expect(details.receiverPhone, '9876543210');
  });

  test('the booking remembered for that load wins', () async {
    await BookingMemory.remember(
      request: _request(),
      vehicleClass: 'pickup_8ft',
      loadId: 'load-old',
      senderName: 'Ravi',
    );
    final details = await loadRebookDetails(_order, apiService: _Api());
    expect(details.goodsType, 'electronics');
    expect(details.weightKg, 750);
    expect(details.fragileItems, isTrue);
    expect(details.loaderCount, 2);
    expect(details.pickupFlexibilityHours, 2);
    expect(details.note, 'Handle with care');
    expect(details.senderName, 'Ravi');
    expect(details.pickup!.pin, '380015');
  });

  test('a remembered booking on the same route fills the gaps', () async {
    await BookingMemory.remember(
      request: _request(),
      vehicleClass: 'pickup_8ft',
    );
    final details = await loadRebookDetails(
      _order,
      apiService: _Api(load: const {}),
    );
    expect(details.isComplete, isTrue);
    expect(details.goodsType, 'electronics');
    expect(details.receiverName, 'Asha');
  });

  test('signing out forgets the bookings', () async {
    await BookingMemory.remember(
      request: _request(),
      vehicleClass: 'pickup_8ft',
      loadId: 'load-old',
    );
    await AppPreferences.clearSession();
    expect(await BookingMemory.byLoadId({'load-old'}), isNull);
  });

  test('missing goods or an unplaced stop is never guessed', () {
    final noGoods = RebookDetails.from([_trip]);
    expect(noGoods.hasRoute, isTrue);
    expect(noGoods.isComplete, isFalse);

    final unplacedStop = RebookDetails.from([
      {
        ..._trip,
        'stops': ['Somewhere'],
      },
      _load,
    ]);
    expect(unplacedStop.hasRoute, isFalse);
  });

  test('shifting orders are recognised', () {
    expect(
      RebookDetails.from([
        {..._trip, 'type': 'office_shifting'},
      ]).shiftingType,
      'office',
    );
    expect(RebookDetails.from([_trip]).shiftingType, isNull);
  });

  Future<_Tracking> pump(
    WidgetTester tester,
    _Api api, {
    bool online = true,
  }) async {
    final tracking = _Tracking(online: online);
    addTearDown(tracking.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<FindingDriverProvider>.value(
        value: tracking,
        child: MaterialApp(
          navigatorKey: AppNavigator.navigatorKey,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => bookAgain(context, _order, apiService: api),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    return tracking;
  }

  testWidgets('nothing is booked until the new fare is confirmed', (
    tester,
  ) async {
    final api = _Api();
    await pump(tester, api);
    expect(api.priced?['goodsType'], 'furniture');
    expect(api.priced?['weightKg'], '500.0');
    expect(find.text('rebook_confirm_message'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('movezo-confirm-cancel')));
    await tester.pumpAndSettle();
    expect(api.booked, isNull);
  });

  testWidgets('confirming books the same vehicle and opens Finding Driver', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Api();
    final tracking = await pump(tester, api);
    await tester.tap(find.byKey(const ValueKey('movezo-confirm-ok')));
    // Finding Driver animates while searching, so it never settles.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(api.booked, {
      'estimateId': 'est-new',
      'vehicleClass': 'pickup_8ft',
      'searchRadiusKm': 10,
    });
    expect(tracking.loadId, 'load-new');
    expect(tracking.isSearching, isTrue);
    expect(find.byType(FindingDriverScreen), findsOneWidget);
    expect(await BookingMemory.byLoadId({'load-new'}), isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('does not book when live updates cannot connect', (tester) async {
    final api = _Api();
    await pump(tester, api, online: false);
    await tester.tap(find.byKey(const ValueKey('movezo-confirm-ok')));
    await tester.pumpAndSettle();
    expect(api.booked, isNull);
    expect(find.text('rebook_failed'), findsOneWidget);
  });

  testWidgets('cancelled orders show Book Again, delivered ones do not', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: CompletedTripDetailsScreen(order: _order)),
    );
    expect(find.byKey(const ValueKey('book-again-9')), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CompletedInvoiceCard(order: _order)),
      ),
    );
    final button = find.byKey(const ValueKey('book-again-9'));
    expect(button, findsOneWidget);

    // Small, on the right of the time, below the amount, on a narrow
    // phone too.
    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CompletedInvoiceCard(
            order: ShipmentOrder(
              tripId: 9,
              id: 'ORD-9',
              driverName: 'Mahesh',
              driverAvatar: '',
              rating: 0,
              totalTrips: 0,
              vehicleInfoKey: 'Pickup',
              status: OrderStatus.cancelled,
              pickupLocationKey:
                  'A very long pickup address near the city centre, Ahmedabad',
              dropoffLocationKey:
                  'An equally long drop address beside the lake, Ahmedabad',
              timestamp: '26 Nov 2026 • 05:20 PM',
              price: '₹12,420',
            ),
          ),
        ),
      ),
    );
    final amount = find.text('₹12,420');
    expect(tester.getSize(button).height, 30);
    expect(tester.getSize(button).width, lessThan(150));
    expect(
      tester.getTopLeft(button).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(amount).dy),
    );
    expect(tester.getTopRight(button).dx, tester.getTopRight(amount).dx);
    final time = find.byKey(const ValueKey('order-card-time'));
    expect(time, findsOneWidget);
    expect(
      tester.getCenter(time).dy,
      moreOrLessEquals(tester.getCenter(button).dy, epsilon: 1),
    );
    expect(
      tester.getTopRight(time).dx,
      lessThanOrEqualTo(tester.getTopLeft(button).dx),
    );
    expect(tester.takeException(), isNull);

    final delivered = ShipmentOrder.fromJson({..._trip, 'status': 'completed'});
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CompletedInvoiceCard(order: delivered)),
      ),
    );
    expect(find.text('book_again'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
