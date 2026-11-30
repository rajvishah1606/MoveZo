import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/vehicle selection/screens/vehicle_selection_screen.dart';
import 'package:provider/provider.dart';
import 'package:movezo/features/home/provider/home_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records the socket step that follows the P-02 choice and stops there.
class _Socket extends FindingDriverProvider {
  var connects = 0;

  @override
  void prepareBooking(
    PricingEstimateResponse estimate, {
    String? vehicleClass,
    String? vehicleName,
    String? receiverName,
    String? receiverPhone,
    String? senderName,
    String? senderPhone,
  }) {}

  @override
  Future<bool> connect() async {
    connects++;
    return false;
  }
}

final _estimate = _quote();

/// A quote for a customer who has referred nobody yet.
final _referralsMissingEstimate = _quote({
  'eligible': false,
  'requiredReferrals': 3,
  'successfulReferrals': 0,
});

PricingEstimateResponse _quote([Map<String, Object>? flexEligibility]) =>
    PricingEstimateResponse.fromApi({
      'data': {
        'flex15Eligibility': ?flexEligibility,
        'estimateId': 'est-p02',
        'currency': 'INR',
        'route': {
          'pickup': {'address': 'A', 'pin': '1', 'lat': 23, 'lng': 72},
          'drop': {'address': 'B', 'pin': '2', 'lat': 24, 'lng': 73},
          'estimatedDistanceKm': 10,
        },
        'options': {'capacityShare': false},
        'vehicles': [
          {
            'estimateId': 'est-p02',
            'vehicleClass': 'two_wheeler_ev',
            'currency': 'INR',
            'total': 1000,
            'savings': {},
            'breakdown': {},
          },
        ],
      },
    });

Future<_Socket> _pumpAndTapFindDriver(
  WidgetTester tester, {
  bool isScheduled = false,
  PricingEstimateResponse? estimate,
}) async {
  tester.view.physicalSize = const Size(1000, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final socket = _Socket();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<FindingDriverProvider>.value(value: socket),
        ChangeNotifierProvider<HomeProvider>(create: (_) => HomeProvider()),
      ],
      child: MaterialApp(
        home: VehicleSelectionScreen(
          estimate: estimate ?? _estimate,
          isScheduled: isScheduled,
        ),
      ),
    ),
  );
  await tester.pump();

  final card = find.byKey(const ValueKey('vehicle-card-two_wheeler_ev'));
  await tester.scrollUntilVisible(
    card,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(card);
  await _settle(tester);
  // The Prohibited Goods declaration is required before Find Driver.
  await tester.tap(find.byKey(const ValueKey('legal-consent-checkbox')));
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('vehicle-find-driver')));
  await _settle(tester);
  return socket;
}

/// The route map/shimmer animate indefinitely, so pump fixed frames.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('Find Driver opens the Instant / Wait & Save sheet first', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final socket = await _pumpAndTapFindDriver(tester);

    expect(find.text('pickup_mode_title'), findsOneWidget);
    expect(socket.connects, 0);

    // Closing the sheet cancels; Find Driver does not continue.
    await tester.tap(find.byKey(const ValueKey('pickup-mode-close')));
    await _settle(tester);
    expect(find.text('pickup_mode_title'), findsNothing);
    expect(socket.connects, 0);

    // Picking a mode and Continue proceeds to find a driver.
    await tester.tap(find.byKey(const ValueKey('vehicle-find-driver')));
    await _settle(tester);
    await tester.tap(find.text('pickup_mode_instant'));
    await tester.pump();
    await tester.tap(find.text('continue'));
    await _settle(tester);
    expect(socket.connects, 1);
  });

  testWidgets('a saved default skips the sheet', (tester) async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.pickupModeDefaultKey: 'wait_and_save',
    });
    final socket = await _pumpAndTapFindDriver(tester);

    expect(find.text('pickup_mode_title'), findsNothing);
    expect(socket.connects, 1);
  });

  testWidgets('missing referrals do not lock Flex 15', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pumpAndTapFindDriver(tester, estimate: _referralsMissingEstimate);

    expect(find.text('pickup_mode_wait_save_body'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    await tester.tap(find.byKey(const ValueKey('pickup-mode-wait-save')));
    await tester.pump();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('scheduled bookings skip the sheet', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final socket = await _pumpAndTapFindDriver(tester, isScheduled: true);

    expect(find.text('pickup_mode_title'), findsNothing);
    expect(socket.connects, 1);
  });

  testWidgets('Find Driver is blocked until the goods declaration is ticked', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final socket = _Socket();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FindingDriverProvider>.value(value: socket),
          ChangeNotifierProvider<HomeProvider>(create: (_) => HomeProvider()),
        ],
        child: MaterialApp(home: VehicleSelectionScreen(estimate: _estimate)),
      ),
    );
    await tester.pump();
    final card = find.byKey(const ValueKey('vehicle-card-two_wheeler_ev'));
    await tester.scrollUntilVisible(
      card,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(card);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('vehicle-find-driver')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('legal-consent-error')), findsOneWidget);
    expect(find.text('pickup_mode_title'), findsNothing);
    expect(socket.connects, 0);
  });

  testWidgets('the picked vehicle shows its fare breakdown before booking', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(home: VehicleSelectionScreen(estimate: _estimate)),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('vehicle-view-breakup')), findsNothing);
    final card = find.byKey(const ValueKey('vehicle-card-two_wheeler_ev'));
    await tester.scrollUntilVisible(
      card,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(card);
    await _settle(tester);
    final breakup = find.byKey(const ValueKey('vehicle-view-breakup'));
    await tester.ensureVisible(breakup);
    await _settle(tester);
    await tester.tap(breakup);
    await _settle(tester);
    expect(find.text('fare_summary_title'), findsOneWidget);
  });
}
