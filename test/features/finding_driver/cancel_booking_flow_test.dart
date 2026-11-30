import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/dashboard/provider/dashboard_provider.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/finding_driver/screens/finding_driver_screen.dart';
import 'package:movezo/features/finding_driver/widgets/booking_menu_actions.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api extends ApiService {
  final calls = <(String, Map<String, dynamic>)>[];

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    calls.add((url, body));
    if (url == ApiEndpoints.chooseLoadVehicle) {
      return {
        'status': true,
        'data': {'loadId': 'load-new'},
      };
    }
    return {'status': true, 'data': {}};
  }

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async => {
    'status': true,
    'data': {},
  };
}

class _OfflineSocket extends FindingDriverProvider {
  _OfflineSocket(_Api api) : super(apiService: api);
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

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  test('Get Another Driver cancels with the reason, then re-books', () async {
    final api = _Api();
    final socket = _OfflineSocket(api);
    addTearDown(socket.dispose);
    socket.prepareBooking(_estimate, vehicleClass: 'pickup_8ft');
    socket.setLoadId('load-7');
    expect(socket.canGetAnotherDriver, isTrue);

    final ok = await socket.requestAnotherDriver(
      reason: 'driver_asked_to_cancel',
    );
    expect(ok, isTrue, reason: socket.bookingActionError);
    expect(api.calls.map((call) => call.$1), [
      ApiEndpoints.cancelLoad('load-7'),
      ApiEndpoints.chooseLoadVehicle,
    ]);
    expect(api.calls.first.$2, {'reason': 'driver_asked_to_cancel'});
    expect(api.calls.last.$2, {
      'estimateId': 'est-1',
      'vehicleClass': 'pickup_8ft',
      'searchRadiusKm': 10,
    });
    expect(socket.loadId, 'load-new');
    expect(socket.isSearching, isTrue);
    expect(socket.tripId, isNull);
  });

  test('the typed comment is sent inside reason', () async {
    final api = _Api();
    final socket = _OfflineSocket(api);
    addTearDown(socket.dispose);
    socket.prepareBooking(_estimate, vehicleClass: 'pickup_8ft');
    socket.setLoadId('load-7');
    await socket.cancelBooking(reason: 'other', note: ' Found a cheaper ride ');
    expect(api.calls.single.$2, {'reason': 'other: Found a cheaper ride'});
  });

  Future<(_Api, _OfflineSocket)> pumpHost(
    WidgetTester tester, {
    required Widget home,
  }) async {
    tester.view.physicalSize = const Size(402, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = _Api();
    final socket = _OfflineSocket(api);
    addTearDown(socket.dispose);
    socket.prepareBooking(_estimate, vehicleClass: 'pickup_8ft');
    socket.setLoadId('load-7');
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<FindingDriverProvider>.value(value: socket),
            ChangeNotifierProvider(create: (_) => DashboardProvider()),
          ],
          child: MaterialApp(
            home: home,
            // "Back to Home" pushes the dashboard route.
            onGenerateRoute: (_) =>
                MaterialPageRoute(builder: (_) => const Text('dashboard-home')),
          ),
        ),
      ),
    );
    await tester.pump();
    return (api, socket);
  }

  testWidgets('searching: reason + comment → Submit cancels straight away', (
    tester,
  ) async {
    final (api, _) = await pumpHost(tester, home: const FindingDriverScreen());

    await tester.tap(find.byKey(const ValueKey('finding-driver-cancel')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('cancel-reason-sheet')), findsOneWidget);
    // The cost is said before confirming.
    expect(find.byKey(const ValueKey('cancel-free-notice')), findsOneWidget);
    // Supplied design: three reasons while searching.
    for (final reason in ['driver_not_allocated', 'changed_my_mind', 'other']) {
      expect(find.byKey(ValueKey('cancel-reason-$reason')), findsOneWidget);
    }

    // Submit without a reason explains instead of cancelling.
    final submit = find.byKey(const ValueKey('cancel-reason-submit'));
    await tester.tap(submit);
    await tester.pump();
    expect(find.byKey(const ValueKey('cancel-reason-error')), findsOneWidget);
    expect(api.calls, isEmpty);

    await tester.tap(
      find.byKey(const ValueKey('cancel-reason-driver_not_allocated')),
    );
    await tester.pump();
    // Figma: the comment box is only for "Other (please specify)".
    expect(find.byKey(const ValueKey('cancel-reason-note')), findsNothing);
    await tester.tap(submit);
    await _settle(tester);

    // No "Sorry" popup while searching: Submit is the last step.
    expect(find.byKey(const ValueKey('cancel-retain-sheet')), findsNothing);
    expect(api.calls.single.$1, ApiEndpoints.cancelLoad('load-7'));
    expect(api.calls.single.$2, {
      'reason': 'driver_not_allocated',
    });
    // The success dialog (cancel_shipment.png) comes before Home.
    expect(find.byKey(const ValueKey('cancel-success-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cancel-success-ok')));
    await _settle(tester);
    expect(find.text('dashboard-home'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('searching: Go Back keeps the search and sends nothing', (
    tester,
  ) async {
    final (api, _) = await pumpHost(tester, home: const FindingDriverScreen());
    await tester.tap(find.byKey(const ValueKey('finding-driver-cancel')));
    await _settle(tester);
    await tester.tap(
      find.byKey(const ValueKey('cancel-reason-changed_my_mind')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('cancel-reason-go-back')));
    await _settle(tester);
    expect(api.calls, isEmpty);
    expect(find.byKey(const ValueKey('cancel-reason-sheet')), findsNothing);
    expect(find.byType(FindingDriverScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('assigned trip: reason → Sorry popup → Get Another Driver', (
    tester,
  ) async {
    final (api, _) = await pumpHost(
      tester,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => cancelBookingFromMenu(context, searching: false),
            child: const Text('cancel shipment'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('cancel shipment'));
    await _settle(tester);

    // "My reason is not listed" + an optional comment.
    await tester.tap(find.byKey(const ValueKey('cancel-reason-other')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('cancel-reason-note')),
      'Driver was rude',
    );
    await tester.tap(find.byKey(const ValueKey('cancel-reason-submit')));
    await _settle(tester);

    expect(find.byKey(const ValueKey('cancel-retain-sheet')), findsOneWidget);
    expect(find.text('cancel_retain_body'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cancel-retain-keep')));
    await _settle(tester);

    expect(api.calls.map((call) => call.$1), [
      ApiEndpoints.cancelLoad('load-7'),
      ApiEndpoints.chooseLoadVehicle,
    ]);
    expect(api.calls.first.$2, {'reason': 'other: Driver was rude'});
    expect(find.byType(FindingDriverScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Android back while searching keeps the search and never '
      'opens the cancel popup', (tester) async {
    final (api, socket) = await pumpHost(
      tester,
      home: const FindingDriverScreen(),
    );
    expect(socket.isSearching, isTrue);

    // System back must be handled by the app, not close the screen.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await _settle(tester);
    expect(find.byKey(const ValueKey('cancel-reason-sheet')), findsNothing);
    expect(find.text('searching_back_hint'), findsOneWidget);
    expect(find.byType(FindingDriverScreen), findsOneWidget);
    expect(socket.isSearching, isTrue);
    expect(api.calls, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a cancel from the server while searching is announced', (
    tester,
  ) async {
    final (api, socket) = await pumpHost(
      tester,
      home: const FindingDriverScreen(),
    );
    socket.handleServerEvent('booking:status', {
      'data': {'status': 'cancelled'},
    });
    await _settle(tester);
    expect(
      find.byKey(const ValueKey('booking-cancelled-dialog')),
      findsOneWidget,
    );
    expect(api.calls, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('app-bar back while searching: reason → Submit cancels', (
    tester,
  ) async {
    final (api, _) = await pumpHost(tester, home: const FindingDriverScreen());

    // The CommonAppBar back button (first InkWell in the app bar).
    await tester.tap(
      find
          .descendant(of: find.byType(AppBar), matching: find.byType(InkWell))
          .first,
    );
    await _settle(tester);
    expect(find.byKey(const ValueKey('cancel-reason-sheet')), findsOneWidget);
    // The cost is said before confirming.
    expect(find.byKey(const ValueKey('cancel-free-notice')), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('cancel-reason-changed_my_mind')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('cancel-reason-submit')));
    await _settle(tester);
    expect(api.calls.single.$1, ApiEndpoints.cancelLoad('load-7'));
    expect(api.calls.single.$2, {'reason': 'changed_my_mind'});
    await tester.tap(find.byKey(const ValueKey('cancel-success-ok')));
    await _settle(tester);
    expect(find.text('dashboard-home'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
