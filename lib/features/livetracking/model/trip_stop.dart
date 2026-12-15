import '../../home/model/booking_route.dart';

/// A trip stop as a flat map. The trip API nests the place under `location`
/// (`{id, sequence, action, status, location: {address, lat, lng, pin}}`);
/// older payloads and the estimate keep `address` / `lat` / `lng` on the stop
/// itself. The place fields are lifted next to the stop's own.
Map<String, dynamic> flatStop(Object? stop) {
  if (stop is! Map) return const {};
  final map = {for (final e in stop.entries) e.key.toString(): e.value};
  final place = map['location'];
  if (place is! Map) return map;
  return {
    for (final e in place.entries) e.key.toString(): e.value,
    ...map,
    // The stop's own `action` / `address` win; the place fills the rest.
    'address': map['address'] ?? place['address'],
  };
}

/// One intermediate stop of a trip, from `stops[]` of the trip detail or
/// tracking snapshot (`id`, `sequence`, `action`, `status`). Stops carry no OTP: only
/// the pickup and the final delivery use one.
class TripStop {
  const TripStop({
    required this.id,
    required this.sequence,
    required this.action,
    required this.status,
    this.address = '',
    this.lat,
    this.lng,
    this.pin = '',
  });

  final String address;
  final double? lat;
  final double? lng;
  final String pin;

  final int id;
  final int sequence;

  /// `pickup`, `load`, `drop`, `unload`, `load_unload` (or legacy `delivery`).
  final String action;
  final String status;

  /// The driver is finished with this stop.
  bool get isDone => status == 'completed' || status == 'skipped';

  factory TripStop.fromJson(Map<dynamic, dynamic> raw) {
    final json = flatStop(raw);
    return TripStop(
      // With the stop's house / shop number (`location.floor`).
      address: RoutePlace.joinParts([
        '${json['floor'] ?? ''}',
        '${json['address'] ?? ''}',
      ]),
      lat: _double(json['lat'] ?? json['latitude']),
      lng: _double(json['lng'] ?? json['longitude']),
      pin: (json['pin'] ?? '').toString().trim(),
      id: _int(json['id'] ?? json['stopId']) ?? 0,
      sequence: _int(json['sequence']) ?? 0,
      action: (json['action'] ?? '').toString().trim().toLowerCase(),
      status: (json['status'] ?? '').toString().trim().toLowerCase(),
    );
  }
}

/// The stops of a trip payload in route order; empty when it carries none
/// (a normal single-drop ride) or they have no ids.
List<TripStop> tripStopsFrom(Map<String, dynamic> data) {
  final route = data['route'];
  final raw = data['stops'] ?? (route is Map ? route['stops'] : null);
  if (raw is! List) return const [];
  final stops = [
    for (final item in raw)
      if (item is Map) TripStop.fromJson(item),
  ].where((stop) => stop.id != 0).toList();
  stops.sort((a, b) => a.sequence.compareTo(b.sequence));
  return stops;
}

double? _double(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('${value ?? ''}');

int? _int(Object? value) =>
    value is num ? value.toInt() : int.tryParse('${value ?? ''}');
