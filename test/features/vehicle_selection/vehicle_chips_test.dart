import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/vehicle selection/provider/vehicle_selection_provider.dart';

PricingEstimateResponse _estimate(List<Map<String, dynamic>> vehicles) =>
    PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'e',
        'currency': 'INR',
        'route': {
          'pickup': {'address': 'A', 'pin': '1', 'lat': 23, 'lng': 72},
          'drop': {'address': 'B', 'pin': '2', 'lat': 24, 'lng': 73},
          'estimatedDistanceKm': 5,
        },
        'options': {'capacityShare': true},
        'vehicles': vehicles,
      },
    });

Map<String, dynamic> _vehicle(
  String vehicleClass,
  num total, [
  Map<String, num> savings = const {},
]) => {
  'estimateId': 'e',
  'vehicleClass': vehicleClass,
  'currency': 'INR',
  'total': total,
  'savings': savings,
  'breakdown': {},
};

void main() {
  test('shows at most two chips in the sheet order', () {
    final provider = VehicleSelectionProvider(
      estimate: _estimate([
        _vehicle('bike', 100, {
          'withoutSavings': 200,
          'ecoDeliveryDiscount': 10,
          'smartReturnDiscount': 20,
          'capacityShareDiscount': 20,
        }),
        _vehicle('truck_14ft', 900),
      ]),
    );
    addTearDown(provider.dispose);
    final bike = provider.vehicles.first;

    expect(provider.isLowestFare(bike), isTrue);
    expect(bike.highlightChips(lowestFare: true), [
      'green_choice',
      'save_more',
    ]);
  });

  test('pooling chip carries the discount percentage', () {
    final provider = VehicleSelectionProvider(
      estimate: _estimate([
        _vehicle('bike', 100),
        _vehicle('truck_14ft', 900, {
          'withoutSavings': 1000,
          'capacityShareDiscount': 100,
        }),
      ]),
    );
    addTearDown(provider.dispose);
    final truck = provider.vehicles.last;

    expect(provider.isLowestFare(truck), isFalse);
    expect(truck.highlightChips(lowestFare: false), [
      'vehicle_chip_pooling_off',
    ]);
  });

  test('no discounts and not cheapest means no chips', () {
    final provider = VehicleSelectionProvider(
      estimate: _estimate([_vehicle('bike', 100), _vehicle('pickup_8ft', 500)]),
    );
    addTearDown(provider.dispose);

    expect(provider.vehicles.last.highlightChips(lowestFare: false), isEmpty);
  });
}
