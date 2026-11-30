import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/vehicle selection/provider/vehicle_selection_provider.dart';

Map<String, dynamic> _quote(Map<String, dynamic> extra) => {
  'estimateId': 'e',
  'vehicleClass': 'bike',
  'currency': 'INR',
  'total': 100,
  'savings': {},
  'breakdown': {},
  ...extra,
};

void main() {
  test('parses nearest-driver ETA and availability aliases', () {
    final eta = VehicleQuote.fromJson(_quote({'nearestDriverEtaMinutes': 3}));
    expect(eta.etaMinutes, 3);
    expect(eta.hasNoDriversNearby, isFalse);

    expect(VehicleQuote.fromJson(_quote({'etaMinutes': '4'})).etaMinutes, 4);
    expect(
      VehicleQuote.fromJson(_quote({'availableDrivers': 0})).hasNoDriversNearby,
      isTrue,
    );
    expect(
      VehicleQuote.fromJson(
        _quote({'driverAvailable': false}),
      ).hasNoDriversNearby,
      isTrue,
    );
  });

  test('missing fields show nothing and keep the card selectable', () {
    final quote = VehicleQuote.fromJson(_quote({}));
    expect(quote.etaMinutes, isNull);
    expect(quote.hasNoDriversNearby, isFalse);
  });

  test('a vehicle with no drivers nearby cannot be selected', () {
    final estimate = PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'e',
        'currency': 'INR',
        'route': {
          'pickup': {'address': 'A', 'pin': '1', 'lat': 23, 'lng': 72},
          'drop': {'address': 'B', 'pin': '2', 'lat': 24, 'lng': 73},
        },
        'options': {},
        'vehicles': [
          _quote({'vehicleClass': 'bike', 'availableDrivers': 0}),
          _quote({'vehicleClass': 'pickup_8ft', 'nearestDriverEtaMinutes': 6}),
        ],
      },
    });
    final provider = VehicleSelectionProvider(estimate: estimate);
    addTearDown(provider.dispose);

    provider.selectVehicle('bike');
    expect(provider.selectedVehicleId, isNull);
    provider.selectVehicle('pickup_8ft');
    expect(provider.selectedVehicleId, 'pickup_8ft');
  });
}
