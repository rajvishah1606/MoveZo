import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/vehicle_policy.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/vehicle selection/provider/vehicle_selection_provider.dart';

PricingEstimateResponse _estimate(int stops) =>
    PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'est',
        'route': {
          'pickup': {'address': 'A', 'lat': 23.0, 'lng': 72.0},
          'drop': {'address': 'B', 'lat': 23.5, 'lng': 72.5},
          'stops': [
            for (var i = 1; i <= stops; i++)
              {'address': 'S$i', 'lat': 23.0 + i / 10, 'lng': 72.0 + i / 10},
          ],
        },
        'vehicles': [
          for (final vehicleClass in [
            'two_wheeler_ev',
            'three_wheeler',
            'tata_ace',
            'pickup_8ft',
            'truck_14ft',
          ])
            {'vehicleClass': vehicleClass, 'total': 100},
        ],
      },
    });

List<String> _offered(int stops) {
  final provider = VehicleSelectionProvider(
    estimate: _estimate(stops),
    loadPickupModeDefault: () async => null,
  );
  final ids = [for (final vehicle in provider.vehicles) vehicle.id];
  expect(provider.hidesVehiclesForStops, ids.length < 5);
  provider.dispose();
  return ids;
}

void main() {
  test('free waiting follows the Pricing Policy', () {
    expect(VehiclePolicy.freeWaitingMinutes('two_wheeler_scooter'), 10);
    expect(VehiclePolicy.freeWaitingMinutes('three_wheeler_cargo'), 15);
    expect(VehiclePolicy.freeWaitingMinutes('tata_ace'), 20);
    expect(VehiclePolicy.freeWaitingMinutes('pickup_9ft'), 25);
    expect(VehiclePolicy.freeWaitingMinutes('truck_14ft'), 45);
    expect(VehiclePolicy.freeWaitingMinutes('truck_17ft'), 60);
    expect(VehiclePolicy.freeWaitingMinutes(null), isNull);
  });

  test('vehicles are offered only for the stops they take', () {
    expect(_offered(2), hasLength(5));
    expect(_offered(3), [
      'two_wheeler_ev',
      'three_wheeler',
      'tata_ace',
      'pickup_8ft',
    ]);
    // The policy allows five, the load API four.
    expect(_offered(4), ['tata_ace', 'pickup_8ft']);
  });
}
