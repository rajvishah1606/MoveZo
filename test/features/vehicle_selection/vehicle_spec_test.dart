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
}
