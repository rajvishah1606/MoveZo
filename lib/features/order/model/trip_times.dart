/// Pickup and drop times from the trip API (`GET /trips/{id}`), each with
/// the translation key that says what kind of time it is.
///
/// The API sends `scheduledAt`, `startedAt`, `arrivalTime`,
/// `destinationArrivedAt`, `completedAt` and `estimatedArrivalAt`; most are
/// `null` until the trip reaches that point. Priority:
/// * pickup — actual (`pickedUpAt` / `startedAt` / `pickupTime`, or the
///   pickup location's `time`) → `Picked up`; else `scheduledAt` →
///   `Scheduled`.
/// * drop — actual (`deliveredAt` / `completedAt` / `destinationArrivedAt` /
///   `dropTime`, or the drop location's `time`) → `Delivered`; else
///   `estimatedArrivalAt` → `Expected`.
/// Nothing is shown when the API has no time (no invented values).
class TripTimes {
  const TripTimes({
    this.pickup,
    this.pickupLabelKey,
    this.drop,
    this.dropLabelKey,
  });

  final DateTime? pickup;

  /// `trip_time_picked_up` or `trip_time_scheduled`.
  final String? pickupLabelKey;
  final DateTime? drop;

  /// `trip_time_delivered` or `trip_time_expected`.
  final String? dropLabelKey;

  factory TripTimes.fromTrip(Map<String, dynamic> trip) {
    final route = _map(trip['route']);
    final pickupLocation = _firstMap([
      route['pickup'],
      trip['pickup'],
      trip['pickupLocation'],
    ]);
    final dropLocation = _firstMap([
      route['drop'],
      route['dropoff'],
      trip['drop'],
      trip['dropoff'],
      trip['dropLocation'],
    ]);

    final pickedUp = _date([
      trip['pickedUpAt'],
      trip['startedAt'],
      trip['pickupTime'],
      pickupLocation['time'],
    ]);
    final scheduled = pickedUp == null ? _date([trip['scheduledAt']]) : null;

    final delivered = _date([
      trip['deliveredAt'],
      trip['completedAt'],
      trip['destinationArrivedAt'],
      trip['dropTime'],
      dropLocation['time'],
    ]);
    final expected = delivered == null
        ? _date([trip['estimatedArrivalAt'], trip['estimatedDropAt']])
        : null;

    return TripTimes(
      pickup: pickedUp ?? scheduled,
      pickupLabelKey: pickedUp != null
          ? 'trip_time_picked_up'
          : scheduled != null
          ? 'trip_time_scheduled'
          : null,
      drop: delivered ?? expected,
      dropLabelKey: delivered != null
          ? 'trip_time_delivered'
          : expected != null
          ? 'trip_time_expected'
          : null,
    );
  }

  /// Unwraps `{data: {...}}` / `{trip: {...}}` envelopes.
  static Map<String, dynamic> root(Map<String, dynamic> source) {
    for (final key in const ['trip', 'data', 'result', 'order']) {
      final nested = _map(source[key]);
      if (nested.isNotEmpty) return nested;
    }
    return source;
  }

  static Map<String, dynamic> _map(dynamic value) => value is Map
      ? value.map((key, item) => MapEntry(key.toString(), item))
      : const {};

  static Map<String, dynamic> _firstMap(List<dynamic> values) {
    for (final value in values) {
      final map = _map(value);
      if (map.isNotEmpty) return map;
    }
    return const {};
  }

  static DateTime? _date(List<dynamic> values) {
    for (final value in values) {
      final parsed = DateTime.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed.toLocal();
    }
    return null;
  }
}
