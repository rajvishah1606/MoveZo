import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/vehicle selection/provider/vehicle_selection_provider.dart';
import 'package:movezo/features/vehicle selection/screens/vehicle_selection_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeLoadApiService extends ApiService {
  final List<String> urls = [];
  final List<Map<String, dynamic>> bodies = [];

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    urls.add(url);
    bodies.add(body);
    return {'status': true, 'data': {}};
  }
}

void main() {
  test('calls only choose-vehicle with the pricing estimate id', () async {
    // The provider reads the saved pickup mode.
    SharedPreferences.setMockInitialValues({});
    final estimate = PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'est-1',
        'currency': 'INR',
        'route': {
          'pickup': {'address': 'A', 'pin': '1', 'lat': 23, 'lng': 72},
          'drop': {'address': 'B', 'pin': '2', 'lat': 24, 'lng': 73},
          'estimatedDistanceKm': 10,
          'scheduledAt': '2026-09-28T16:00:00.000Z',
        },
        'options': {'capacityShare': false},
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
    final api = FakeLoadApiService();
    final provider = VehicleSelectionProvider(
      estimate: estimate,
      apiService: api,
    );
    addTearDown(provider.dispose);
    provider.selectVehicle('pickup_8ft');

    expect(await provider.chooseVehicle(), isTrue);
    expect(api.urls, [ApiEndpoints.chooseLoadVehicle]);
    expect(api.bodies.first, {
      'estimateId': 'est-1',
      'vehicleClass': 'pickup_8ft',
      'searchRadiusKm': 10,
    });
  });

  testWidgets('vehicle selection is smooth and has no shadow', (tester) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final estimate = PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'est-shadow',
        'currency': 'INR',
        'route': {
          'pickup': {'address': 'A', 'pin': '1', 'lat': 23, 'lng': 72},
          'drop': {'address': 'B', 'pin': '2', 'lat': 24, 'lng': 73},
          'estimatedDistanceKm': 10,
          'scheduledAt': '2026-09-28T16:00:00.000Z',
        },
        'options': {'capacityShare': false},
        'vehicles': [
          {
            'estimateId': 'est-shadow',
            'vehicleClass': 'pickup_8ft',
            'currency': 'INR',
            'total': 1000,
            'savings': {},
            'breakdown': {},
          },
        ],
      },
    });

    await tester.pumpWidget(
      MaterialApp(home: VehicleSelectionScreen(estimate: estimate)),
    );
    await tester.pump();

    final cardFinder = find.byKey(const ValueKey('vehicle-card-pickup_8ft'));
    await tester.scrollUntilVisible(
      cardFinder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    final gesture = await tester.startGesture(tester.getCenter(cardFinder));
    await tester.pump(const Duration(milliseconds: 120));

    var transition = tester.widget<AnimatedScale>(
      find.byKey(const ValueKey('vehicle-card-transition-pickup_8ft')),
    );
    expect(transition.scale, 0.985);

    await gesture.up();
    await tester.pump();

    transition = tester.widget<AnimatedScale>(
      find.byKey(const ValueKey('vehicle-card-transition-pickup_8ft')),
    );
    expect(transition.scale, 1);
    expect(transition.duration, const Duration(milliseconds: 120));

    final inkWell = tester.widget<InkWell>(
      find.ancestor(of: cardFinder, matching: find.byType(InkWell)).first,
    );
    expect(
      inkWell.overlayColor?.resolve({WidgetState.pressed}),
      Colors.transparent,
    );

    await tester.pump(const Duration(milliseconds: 350));

    final card = tester.widget<AnimatedContainer>(cardFinder);
    final decoration = card.decoration! as BoxDecoration;
    expect(decoration.boxShadow, isNull);
    expect(card.duration, const Duration(milliseconds: 360));
    expect(tester.takeException(), isNull);
  });
}
