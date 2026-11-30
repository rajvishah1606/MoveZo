import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/utils/vehicle_category.dart';

void main() {
  test('API vehicle classes map to customer-facing categories', () {
    const expected = {
      'two_wheeler_scooter': 'Two Wheeler',
      'two_wheeler_petrol': 'Two Wheeler',
      'lineup_two_wheeler': 'Two Wheeler',
      'two_wheeler_ev': 'Two Wheeler',
      'bike': 'Two Wheeler',
      'motorcycle': 'Two Wheeler',
      'scooter': 'Two Wheeler',
      '2w_cargo': 'Two Wheeler',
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
  });

  test('unknown classes are title-cased; blank is null', () {
    expect(vehicleCategoryLabel('cargo_van', english: true), 'Cargo Van');
    expect(vehicleCategoryLabel('', english: true), isNull);
    expect(vehicleCategoryLabel(null), isNull);
  });

  test('without english: the translation key is used', () {
    // Tests run without easy_localization, so `.tr()` returns the key.
    expect(
      vehicleCategoryLabel('two_wheeler_scooter'),
      'vehicle_category_two_wheeler',
    );
  });
}
