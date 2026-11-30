import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/finding_driver/screens/finding_driver_screen.dart';
import 'package:movezo/features/vehicle selection/provider/vehicle_selection_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api extends ApiService {
  final calls = <(String, String, Map<String, dynamic>)>[];
  Object? fail;
  dynamic response = {'status': true, 'data': {}};

  Future<dynamic> _record(String m, String url, Map<String, dynamic> b) async {
    calls.add((m, url, b));
    if (fail != null) throw fail!;
    return response;
  }

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) => _record('POST', url, body);

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) =>
      _record('GET', url, const {});

  @override
  Future<dynamic> patch(
    String url,
    Map<String, dynamic> body, {
    bool requiresAuth = false,
  }) => _record('PATCH', url, body);
}

/// Never opens a real socket.
class _OfflineSocket extends FindingDriverProvider {
  _OfflineSocket() : super(apiService: _Api());

  @override
  Future<bool> connect() async => false;
}

final _estimate = PricingEstimateResponse.fromApi({
  'data': {
    'estimateId': 'est-1',
    'currency': 'INR',
    'route': {
      'pickup': {'address': 'A', 'pin': '1', 'lat': 23, 'lng': 72},
      'drop': {'address': 'B', 'pin': '2', 'lat': 24, 'lng': 73},
      'stops': [],
      'estimatedDistanceKm': 10,
    },
    'options': {},
    'vehicles': [
      {
        'estimateId': 'est-1',
        'vehicleClass': 'pickup_8ft',
        'currency': 'INR',
        'total': 1000,
        'savings': {},
        'breakdown': {},
      },
    ],
  },
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  test('cancel posts to the load cancel endpoint with a reason', () async {
    final api = _Api();
    final socket = FindingDriverProvider(apiService: api);
    addTearDown(socket.dispose);
    socket.prepareBooking(_estimate);
    socket.setLoadId('load-7');

    expect(await socket.cancelBooking(reason: 'changed_my_mind'), isTrue);
    expect(api.calls.single.$1, 'POST');
    expect(api.calls.single.$2, ApiEndpoints.cancelLoad('load-7'));
    expect(api.calls.single.$3, {'reason': 'changed_my_mind'});
    expect(socket.bookingStage, CustomerBookingStage.cancelled);
  });

  test('shifting bookings cancel through the shifting endpoint', () async {
    final api = _Api();
    final socket = FindingDriverProvider(apiService: api);
    addTearDown(socket.dispose);
    socket.prepareShiftingBooking('sb-3', 'home');

    expect(await socket.cancelBooking(reason: 'x'), isTrue);
    expect(api.calls.single.$2, ApiEndpoints.cancelShiftingBooking('sb-3'));
  });

  test('without a load id nothing is sent and the user is told', () async {
    final api = _Api();
    final socket = FindingDriverProvider(apiService: api);
    addTearDown(socket.dispose);
    socket.prepareBooking(_estimate);

    expect(await socket.cancelBooking(reason: 'x'), isFalse);
    expect(api.calls, isEmpty);
    expect(socket.bookingActionError, 'booking_not_ready');
  });

  test('a new booking forgets the previous load id', () async {
    final socket = FindingDriverProvider(apiService: _Api());
    addTearDown(socket.dispose);
    socket.handleServerEvent('booking:status', {
      'data': {'loadId': 'old', 'status': 'searching_driver'},
    });
    socket.prepareBooking(_estimate);
    expect(socket.loadId, isNull);
  });

  test('server refusal keeps its message', () async {
    final api = _Api()
      ..fail = ApiException(statusCode: 409, message: 'Load already picked up');
    final socket = FindingDriverProvider(apiService: api);
    addTearDown(socket.dispose);
    socket.prepareBooking(_estimate);
    socket.setLoadId('load-7');

    expect(await socket.cancelBooking(reason: 'x'), isFalse);
    expect(socket.bookingActionError, 'Load already picked up');
    expect(socket.bookingStage, isNot(CustomerBookingStage.cancelled));
  });

  test('change drop patches the load and updates the tracked route', () async {
    final api = _Api();
    final socket = FindingDriverProvider(apiService: api);
    addTearDown(socket.dispose);
    socket.prepareBooking(_estimate);
    socket.setLoadId('load-7');

    expect(
      await socket.changeDropLocation(
        address: 'New drop',
        latitude: 23.5,
        longitude: 72.5,
        pin: '380001',
      ),
      isTrue,
    );
    final (method, url, body) = api.calls.single;
    expect(method, 'PATCH');
    expect(url, ApiEndpoints.load('load-7'));
    expect(body['drop'], {
      'address': 'New drop',
      'pin': '380001',
      'lat': 23.5,
      'lng': 72.5,
    });
    expect(socket.dropAddress, 'New drop');
    expect(socket.pickupAddress, 'A');
  });

  test('Home shifting drop uses its endpoint; Office cannot change', () async {
    final api = _Api();
    final socket = FindingDriverProvider(apiService: api);
    addTearDown(socket.dispose);
    socket.prepareShiftingBooking('sb-3', 'home');
    await socket.changeDropLocation(address: 'X', latitude: 1, longitude: 2);
    expect(
      api.calls.single.$2,
      ApiEndpoints.homeShifting('sb-3', 'drop-location'),
    );
    expect(api.calls.single.$3, {
      'address': 'X',
      'latitude': 1,
      'longitude': 2,
    });

    socket.prepareShiftingBooking('sb-4', 'office');
    expect(socket.canChangeDrop, isFalse);
  });

  test('choose-vehicle keeps the created load id', () async {
    final api = _Api()
      ..response = {
        'status': true,
        'data': {'loadId': 'load-55'},
      };
    final provider = VehicleSelectionProvider(
      estimate: _estimate,
      apiService: api,
      loadPickupModeDefault: () async => null,
      savePickupModeDefault: (_) async {},
    );
    addTearDown(provider.dispose);
    provider.selectVehicle('pickup_8ft');
    expect(await provider.chooseVehicle(), isTrue);
    expect(provider.loadId, 'load-55');
  });

  test('booking facts and load details for Order details', () async {
    final api = _Api()
      ..response = {
        'status': true,
        'data': {
          'orderNumber': 'ORD-458921',
          'goods': {'type': 'furniture'},
        },
      };
    final socket = FindingDriverProvider(apiService: api);
    addTearDown(socket.dispose);
    socket.prepareBooking(
      _estimate,
      vehicleClass: 'pickup_8ft',
      vehicleName: 'Pickup 8 ft',
      receiverName: ' Asha ',
      receiverPhone: '',
    );
    socket.setLoadId('3f1c2a4e-1111-4222-8333-444455556666');

    expect(socket.bookingReceiverName, 'Asha');
    expect(socket.bookingReceiverPhone, isNull);
    expect(socket.orderLabel, '#3F1C2A4E');

    final load = await socket.fetchLoadDetails();
    expect(api.calls.single.$2, ApiEndpoints.load(socket.loadId!));
    expect(load?['goods'], {'type': 'furniture'});
    expect(socket.orderLabel, 'ORD-458921');
  });

  testWidgets('Finding Driver design: trip title, cards and actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final socket = _OfflineSocket();
    addTearDown(socket.dispose);
    socket.prepareBooking(_estimate);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ChangeNotifierProvider<FindingDriverProvider>.value(
          value: socket,
          child: const MaterialApp(home: FindingDriverScreen()),
        ),
      ),
    );
    await tester.pump();

    // The ••• menu is replaced by on-page actions from the design.
    expect(find.byIcon(Icons.more_horiz), findsNothing);
    for (final key in [
      'finding-driver-share',
      'finding-driver-accept-countdown',
      'finding-driver-route',
      'finding-driver-view-details',
      'finding-driver-payment',
      'finding-driver-view-breakup',
      'finding-driver-contact-support',
      'finding-driver-cancel',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }

    expect(
      find.byKey(const ValueKey('finding-driver-change-vehicle')),
      findsNothing,
    );

    // Pickup and drop addresses use up to two lines.
    final addresses = tester.widgetList<Text>(
      find.byKey(const ValueKey('finding-driver-route-address')),
    );
    expect(addresses, hasLength(2));
    expect(addresses.every((text) => text.maxLines == 2), isTrue);

    // While searching there is no trip, so Share explains instead.
    await tester.tap(find.byKey(const ValueKey('finding-driver-share')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('share_tracking_after_assign'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
