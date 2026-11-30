import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/utils/vehicle_category.dart';

void main() {
  test(
    'API vehicle classes map to customer-facing names (two-wheelers: Bike or Scooter)',
    () {
      const expected = {
        'two_wheeler_scooter': 'Scooter',
        'two_wheeler_petrol': 'Bike',
        'lineup_two_wheeler': 'Bike',
        'two_wheeler_ev': 'Bike',
        'bike': 'Bike',
        'motorcycle': 'Bike',
        'scooter': 'Scooter',
        '2w_cargo': 'Bike',
        'bicycle': 'Bicycle',
        'cycle': 'Bicycle',
        'three_wheeler': 'Three Wheeler',
        'three_wheeler_cargo': 'Three Wheeler',
        '3w_electric': 'Three Wheeler',
        'pickup_8ft': 'Pickup',
        'pickup_9ft': 'Pickup',
        'truck_14ft': 'Truck',
        'truck_19ft': 'Truck',
        'mini_truck': 'Truck',
        'tata_ace': 'Truck',
        'eicher_14ft': 'Truck',
        'TRUCK_19FT': 'Truck',
      };
      expected.forEach((vehicleClass, label) {
        expect(
          vehicleCategoryLabel(vehicleClass, english: true),
          label,
          reason: vehicleClass,
        );
      });
    },
  );

  test('unknown classes are title-cased; blank is null', () {
    expect(vehicleCategoryLabel('cargo_van', english: true), 'Cargo Van');
    expect(vehicleCategoryLabel('', english: true), isNull);
    expect(vehicleCategoryLabel(null), isNull);
  });

  test('without english: the translation key is used', () {
    // Tests run without easy_localization, so `.tr()` returns the key.
    expect(vehicleCategoryLabel('two_wheeler_scooter'), 'vehicle_name_scooter');
  });
}
