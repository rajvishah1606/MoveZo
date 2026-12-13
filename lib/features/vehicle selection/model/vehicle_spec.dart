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
  static const cycle = VehicleSpec(
    key: 'cycle',
    maxWeightKg: 5,
    lengthCm: 40,
    widthCm: 30,
    heightCm: 30,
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
  static const truck19ft = VehicleSpec(
    key: 'truck_19ft',
    maxWeightKg: 15000,
    lengthCm: 580,
    widthCm: 210,
    heightCm: 210,
  );

  /// The name shown for [vehicleClass]. Classes that share a spec row but are
  /// different vehicles (bike, scooter, EV) get their own, so a list never
  /// shows "2 Wheeler" three times. Null for an unknown class.
  static String? nameKeyFor(String vehicleClass) {
    final value = vehicleClass.trim().toLowerCase();
    return switch (value) {
      'two_wheeler_petrol' => 'vehicle_name_bike',
      'two_wheeler_scooter' => 'vehicle_name_scooter',
      'two_wheeler_ev' => 'vehicle_name_bike_ev',
      'three_wheeler_ev' => 'vehicle_name_three_wheeler_ev',
      'three_wheeler_cargo' => 'vehicle_name_three_wheeler_cargo',
      _ => forClass(value)?.nameKey,
    };
  }

  /// Spec for an API vehicle class, or null when the Vehicle Specs tab has
  /// no row for it.
  static VehicleSpec? forClass(String vehicleClass) {
    final value = vehicleClass.trim().toLowerCase();
    if (value.isEmpty) return null;
    bool has(List<String> words) => words.any(value.contains);
    final tokens = value.split(RegExp(r'[^a-z0-9]+')).toSet();
    // Keyword matching, so backend classes such as `two_wheeler_petrol` or
    // `two_wheeler_ev` get the same sheet as `bike`. Order matters:
    // `motorcycle` contains "cycle", `truck_19ft` contains "truck".
    if (has(['19ft', '19_ft'])) return truck19ft;
    if (has(['14ft', '14_ft'])) return truck14ft;
    // Only the 8 ft pickup has a row: a 9 ft pickup (`pickup_9ft`) must not
    // show 8 ft sizes, so it keeps the API's own name and no (i).
    if (has(['pickup', 'pick_up'])) {
      return RegExp(r'\d+\s*_?ft').hasMatch(value) && !has(['8ft', '8_ft'])
          ? null
          : pickup8ft;
    }
    if (has([
          'two_wheeler',
          'twowheeler',
          'scooter',
          'scooty',
          'bike',
          'motorcycle',
        ]) ||
        tokens.contains('2w')) {
      return twoWheeler;
    }
    if (has(['bicycle', 'cycle'])) return cycle;
    if (has(['three_wheeler', 'threewheeler', 'rickshaw']) ||
        tokens.contains('3w')) {
      return threeWheeler;
    }
    if (has(['mini_truck', 'tata_ace']) || tokens.contains('ace')) {
      return tataAce;
    }
    return null;
  }
}
