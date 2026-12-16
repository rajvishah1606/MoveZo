import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/route_swap_button.dart';
import 'package:movezo/features/fare%20estimation/model/pricing_estimate_request.dart';
import 'package:movezo/features/fare%20estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/vehicle%20selection/provider/vehicle_selection_provider.dart';
import 'package:movezo/features/vehicle%20selection/widgets/route_edit_card.dart';
import 'package:provider/provider.dart';

PricingPoint _point(String address) =>
    PricingPoint(address: address, pin: '382421', lat: 23.1, lng: 72.5);

Future<void> _pumpCard(WidgetTester tester, {required int stops}) async {
  tester.view.physicalSize = const Size(320, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final provider = VehicleSelectionProvider(
    estimate: PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'e1',
        'route': {'estimatedDistanceKm': 12.6},
      },
    }),
    request: PricingEstimateRequest(
      vehicleClass: 'bike',
      distanceKm: 12.6,
      pickup: _point('1M-I, Ghanchiwad, Kalol, Gujarat'),
      drop: _point('hsj, QATower, Adalaj, Gujarat 382421, India'),
      stops: [for (var i = 1; i <= stops; i++) _point('Stop address $i')],
      scheduledAt: DateTime(2026, 12, 15),
      weightKg: 5,
      goodsType: 'clothing',
      fragileItems: false,
      ecoDelivery: false,
      smartReturnSaver: false,
      pickupFlexibilityHours: 0,
      capacityShare: false,
      loaderCount: 0,
      protectShipment: false,
      termsAccepted: true,
      toll: 0,
      flexibleReturn: false,
    ),
    loadPickupModeDefault: () async => null,
    savePickupModeDefault: (_) async {},
  );
  addTearDown(provider.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(20),
            child: RouteEditCard(),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('Swap sits on the right, between pickup and drop', (
    tester,
  ) async {
    await _pumpCard(tester, stops: 0);
    final swap = tester.getRect(find.byType(RouteSwapButton));
    final pickup = tester.getRect(
      find.byKey(const ValueKey('vehicle-edit-pickup')),
    );
    final drop = tester.getRect(
      find.byKey(const ValueKey('vehicle-edit-drop')),
    );
    expect(swap.center.dy, closeTo((pickup.top + drop.bottom) / 2, 1));
    expect(swap.center.dx, greaterThan(pickup.center.dx));
    expect(swap.right, lessThanOrEqualTo(pickup.right));
    expect(tester.takeException(), isNull);
  });

  for (final stops in [1, 4]) {
    testWidgets('no Swap with $stops stop(s)', (tester) async {
      await _pumpCard(tester, stops: stops);
      expect(find.byType(RouteSwapButton), findsNothing);
      for (var i = 1; i <= stops; i++) {
        expect(find.byKey(ValueKey('vehicle-edit-stop-$i')), findsOneWidget);
        expect(find.byKey(ValueKey('vehicle-remove-stop-$i')), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('RouteSwapButton calls onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(child: RouteSwapButton(onTap: () => taps++)),
      ),
    );
    await tester.tap(find.byType(RouteSwapButton));
    expect(taps, 1);
  });
}
