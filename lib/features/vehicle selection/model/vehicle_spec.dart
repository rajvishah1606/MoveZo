/// Load-space specification shown in a vehicle's (i) sheet. Values come from
/// the audit workbook's Vehicle Specs tab; copy lives in the translation
/// files as `vehicle_spec_<key>_name` / `_fleet` / `_good_for`.
class VehicleSpec {
  const VehicleSpec({
    required this.key,
    required this.maxWeightKg,
    required this.lengthCm,
    required this.widthCm,
    required this.heightCm,
  });

  final String key;
  final int maxWeightKg;
  final int lengthCm;
  final int widthCm;
  final int heightCm;

  String get nameKey => 'vehicle_spec_${key}_name';
  String get fleetKey => 'vehicle_spec_${key}_fleet';
  String get goodForKey => 'vehicle_spec_${key}_good_for';

  static const twoWheeler = VehicleSpec(
    key: 'two_wheeler',
    maxWeightKg: 20,
    lengthCm: 40,
    widthCm: 40,
    heightCm: 40,
  );
  static const threeWheeler = VehicleSpec(
    key: 'three_wheeler',
    maxWeightKg: 500,
    lengthCm: 150,
    widthCm: 120,
    heightCm: 120,
  );
  static const tataAce = VehicleSpec(
    key: 'tata_ace',
    maxWeightKg: 750,
    lengthCm: 220,
    widthCm: 150,
    heightCm: 150,
  );
  static const pickup8ft = VehicleSpec(
    key: 'pickup_8ft',
    maxWeightKg: 1500,
    lengthCm: 245,
    widthCm: 160,
    heightCm: 170,
  );
  static const truck14ft = VehicleSpec(
    key: 'truck_14ft',
    maxWeightKg: 2500,
    lengthCm: 430,
    widthCm: 180,
    heightCm: 180,
  );

  /// Spec for an API vehicle class, or null when the Vehicle Specs tab has
  /// no row for it yet (cycle, truck_19ft).
  static VehicleSpec? forClass(String vehicleClass) =>
      switch (vehicleClass.trim().toLowerCase()) {
        'bike' || 'scooter' || 'two_wheeler' => twoWheeler,
        'three_wheeler' => threeWheeler,
        'mini_truck' || 'tata_ace' => tataAce,
        'pickup_8ft' || 'pickup' => pickup8ft,
        'truck_14ft' => truck14ft,
        _ => null,
      };
}
