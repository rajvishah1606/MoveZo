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
  ///
  /// Live vehicle types (admin rate card, 30 Nov 2026) use variant codes:
  /// every `two_wheeler_*` is the 2 Wheeler row, every `three_wheeler_*` the
  /// 3 Wheeler row and `eicher_14ft` the 14 ft truck. Pickup 9 ft, truck
  /// 17 ft and bicycle have no row in the specs sheet, so they get none.
  static VehicleSpec? forClass(String vehicleClass) {
    final code = vehicleClass.trim().toLowerCase();
    if (code.startsWith('two_wheeler')) return twoWheeler;
    if (code.startsWith('three_wheeler')) return threeWheeler;
    return switch (code) {
      'bike' || 'scooter' => twoWheeler,
      'mini_truck' || 'tata_ace' => tataAce,
      'pickup_8ft' || 'pickup' => pickup8ft,
      'truck_14ft' || 'eicher_14ft' => truck14ft,
      _ => null,
    };
  }

  /// Translation key of the variant a live code adds to its row name
  /// (`two_wheeler_ev` → EV), or null.
  static String? variantKeyForClass(String vehicleClass) {
    final code = vehicleClass.trim().toLowerCase();
    if (!code.startsWith('two_wheeler_') &&
        !code.startsWith('three_wheeler_')) {
      return null;
    }
    return switch (code.substring(code.indexOf('_wheeler_') + 9)) {
      'ev' => 'vehicle_variant_ev',
      'petrol' => 'vehicle_variant_petrol',
      'scooter' => 'vehicle_variant_scooter',
      'cargo' => 'vehicle_variant_cargo',
      _ => null,
    };
  }
}
