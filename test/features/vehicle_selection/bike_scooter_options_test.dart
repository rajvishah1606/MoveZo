import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/vehicle selection/provider/vehicle_selection_provider.dart';

PricingEstimateResponse _estimate(List<String> classes) =>
    PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'e',
        'currency': 'INR',
        'route': {
          'pickup': {'address': 'A', 'pin': '1', 'lat': 23, 'lng': 72},
          'drop': {'address': 'B', 'pin': '2', 'lat': 24, 'lng': 73},
          'estimatedDistanceKm': 2,
        },
        'options': {'capacityShare': false},
        'vehicles': [
          for (final vehicleClass in classes)
            {
              'estimateId': 'e',
              'vehicleClass': vehicleClass,
              'currency': 'INR',
              'total': 117,
              'savings': const <String, num>{},
              'breakdown': const <String, dynamic>{},
            },
        ],
      },
    });

List<String> _ids(List<String> classes) {
  final provider = VehicleSelectionProvider(estimate: _estimate(classes));
  addTearDown(provider.dispose);
  return provider.vehicles.map((vehicle) => vehicle.id).toList();
}

void main() {
  test('two-wheelers are offered only as Bike and Scooter', () {
    // Live quote: petrol, scooter and EV two-wheelers.
    expect(
      _ids([
        'bicycle',
        'two_wheeler_petrol',
        'two_wheeler_scooter',
        'two_wheeler_ev',
        'three_wheeler_cargo',
      ]),
      [
        'bicycle',
        'two_wheeler_petrol',
        'two_wheeler_scooter',
        'three_wheeler_cargo',
      ],
    );
    // With no petrol bike quoted, the EV stays as the Bike.
    expect(_ids(['two_wheeler_ev', 'two_wheeler_scooter']), [
      'two_wheeler_ev',
      'two_wheeler_scooter',
    ]);
  });

  test('two-wheeler cards are named Bike or Scooter', () {
    final provider = VehicleSelectionProvider(
      estimate: _estimate(['two_wheeler_petrol', 'two_wheeler_scooter']),
    );
    addTearDown(provider.dispose);
    // Tests run without easy_localization, so `.tr()` returns the key.
    expect(provider.vehicles.map((vehicle) => vehicle.name), [
      'vehicle_name_bike',
      'vehicle_name_scooter',
    ]);
  });
}
