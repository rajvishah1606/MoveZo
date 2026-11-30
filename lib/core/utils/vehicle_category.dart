import 'package:easy_localization/easy_localization.dart';

/// Customer-facing vehicle category for an API `vehicleClass`, so trips and
/// orders show "Scooter" instead of `two_wheeler_scooter`:
///
/// | class contains                                        | shows         |
/// |-------------------------------------------------------|---------------|
/// | scooter, scooty                                       | Scooter       |
/// | other two-wheelers (petrol, EV, bike, motorcycle, 2w) | Bike          |
/// | bicycle, cycle                                        | Bicycle       |
/// | three_wheeler, 3w, auto, rickshaw                     | Three Wheeler |
/// | pickup                                                | Pickup        |
/// | truck, mini_truck, tata_ace, ace, eicher, tempo, lcv  | Truck         |
///
/// Matching is by keyword (case-insensitive), so new backend classes such as
/// `two_wheeler_ev` or `truck_19ft` are grouped automatically. Anything else
/// falls back to the class title-cased (`van` → `Van`).
String? vehicleCategoryKey(String? vehicleClass) {
  final value = vehicleClass?.trim().toLowerCase() ?? '';
  if (value.isEmpty) return null;
  bool has(List<String> words) => words.any(value.contains);
  final tokens = value.split(RegExp(r'[^a-z0-9]+')).toSet();

  // Two-wheelers first: `motorcycle` also contains "cycle".
  if (has(['two_wheeler', 'twowheeler', 'two wheeler', 'scooter', 'scooty']) ||
      has(['motorcycle', 'motorbike', 'bike']) && !has(['bicycle']) ||
      tokens.contains('2w')) {
    return 'vehicle_category_two_wheeler';
  }
  if (has(['bicycle', 'cycle'])) return 'vehicle_category_bicycle';
  if (has(['three_wheeler', 'threewheeler', 'three wheeler', 'rickshaw']) ||
      tokens.contains('3w') ||
      tokens.contains('auto')) {
    return 'vehicle_category_three_wheeler';
  }
  if (has(['pickup', 'pick_up'])) return 'vehicle_category_pickup';
  if (has(['truck', 'eicher', 'tempo', 'lcv', 'tata_ace']) ||
      tokens.contains('ace')) {
    return 'vehicle_category_truck';
  }
  return null;
}

/// Two-wheelers are shown only as Bike or Scooter (owner rule 30 Nov 2026):
/// `vehicle_name_scooter` for scooter classes, `vehicle_name_bike` for every
/// other two-wheeler (petrol, EV, motorcycle). Null for other vehicles.
String? twoWheelerNameKey(String? vehicleClass) {
  if (vehicleCategoryKey(vehicleClass) != 'vehicle_category_two_wheeler') {
    return null;
  }
  final value = vehicleClass!.toLowerCase();
  return value.contains('scooter') || value.contains('scooty')
      ? 'vehicle_name_scooter'
      : 'vehicle_name_bike';
}

const _english = {
  'vehicle_name_bike': 'Bike',
  'vehicle_name_scooter': 'Scooter',
  'vehicle_category_two_wheeler': 'Two Wheeler',
  'vehicle_category_bicycle': 'Bicycle',
  'vehicle_category_three_wheeler': 'Three Wheeler',
  'vehicle_category_pickup': 'Pickup',
  'vehicle_category_truck': 'Truck',
};

/// Display name for [vehicleClass]: the translated category, or the class
/// title-cased when no category matches. [english] skips translation (for
/// the English-only invoice PDF). Null/blank input returns null.
String? vehicleCategoryLabel(String? vehicleClass, {bool english = false}) {
  final value = vehicleClass?.trim() ?? '';
  if (value.isEmpty) return null;
  final key = twoWheelerNameKey(value) ?? vehicleCategoryKey(value);
  if (key != null) return english ? _english[key] : key.tr();
  return value
      .replaceAll(RegExp(r'[_\-]+'), ' ')
      .split(' ')
      .where((word) => word.isNotEmpty)
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');
}
