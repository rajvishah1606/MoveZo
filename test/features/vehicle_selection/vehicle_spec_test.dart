import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/vehicle selection/model/vehicle_spec.dart';

void main() {
  test('API vehicle classes map to the Vehicle Specs rows', () {
    expect(VehicleSpec.forClass('bike'), VehicleSpec.twoWheeler);
    expect(VehicleSpec.forClass('three_wheeler'), VehicleSpec.threeWheeler);
    expect(VehicleSpec.forClass('mini_truck'), VehicleSpec.tataAce);
    expect(VehicleSpec.forClass('pickup_8ft'), VehicleSpec.pickup8ft);
    expect(VehicleSpec.forClass('truck_14ft'), VehicleSpec.truck14ft);
  });

  test('classes without a Vehicle Specs row get no (i) sheet', () {
    expect(VehicleSpec.forClass('cycle'), isNull);
    expect(VehicleSpec.forClass('truck_19ft'), isNull);
  });

  test('2 Wheeler matches the founder-given spec', () {
    const spec = VehicleSpec.twoWheeler;
    expect(spec.maxWeightKg, 20);
    expect([spec.lengthCm, spec.widthCm, spec.heightCm], [40, 40, 40]);
    expect(spec.fleetKey, 'vehicle_spec_two_wheeler_fleet');
  });

  test('live variant codes map to their Vehicle Specs rows', () {
    for (final code in [
      'two_wheeler_ev',
      'two_wheeler_petrol',
      'two_wheeler_scooter',
    ]) {
      expect(VehicleSpec.forClass(code), VehicleSpec.twoWheeler, reason: code);
    }
    expect(VehicleSpec.forClass('three_wheeler_ev'), VehicleSpec.threeWheeler);
    expect(
      VehicleSpec.forClass('three_wheeler_cargo'),
      VehicleSpec.threeWheeler,
    );
    expect(VehicleSpec.forClass('eicher_14ft'), VehicleSpec.truck14ft);
    // No row in the specs sheet: nothing is invented for them.
    expect(VehicleSpec.forClass('pickup_9ft'), isNull);
    expect(VehicleSpec.forClass('truck_17ft'), isNull);
    expect(VehicleSpec.forClass('bicycle'), isNull);
  });

  test('variant names come from the code', () {
    expect(
      VehicleSpec.variantKeyForClass('two_wheeler_ev'),
      'vehicle_variant_ev',
    );
    expect(
      VehicleSpec.variantKeyForClass('three_wheeler_cargo'),
      'vehicle_variant_cargo',
    );
    expect(VehicleSpec.variantKeyForClass('tata_ace'), isNull);
    expect(VehicleSpec.variantKeyForClass('two_wheeler'), isNull);
  });
}
