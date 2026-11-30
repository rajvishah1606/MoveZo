const _plateKeys = [
  'registrationNumber',
  'registrationNo',
  'numberPlate',
  'vehicleNumber',
  'plateNumber',
  'regNo',
];

/// Vehicle registration (plate) number for the Live Tracking driver card.
///
/// The `driver:assigned` socket vehicle often carries only `{id,
/// vehicleClass}`, so this reads the socket vehicle first, then the vehicle
/// nested in the trip payload (`vehicle` / `assignedVehicle` /
/// `vehicleDetails`, also under `trip`), then flat trip keys. Returns the
/// trimmed, upper-cased plate, or null when none is present.
String? vehicleNumberFrom(
  Map<String, dynamic>? vehicle, [
  Map<String, dynamic>? trip,
]) {
  final sources = <Map?>[
    vehicle,
    ..._nestedVehicles(trip),
    if (trip?['trip'] is Map) ..._nestedVehicles(trip!['trip'] as Map),
    trip,
    if (trip?['trip'] is Map) trip!['trip'] as Map,
  ];
  for (final source in sources) {
    if (source == null) continue;
    for (final key in _plateKeys) {
      final value = source[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value.toUpperCase();
    }
  }
  return null;
}

Iterable<Map> _nestedVehicles(Map? trip) sync* {
  if (trip == null) return;
  for (final key in const ['vehicle', 'assignedVehicle', 'vehicleDetails']) {
    final value = trip[key];
    if (value is Map) yield value;
  }
}
