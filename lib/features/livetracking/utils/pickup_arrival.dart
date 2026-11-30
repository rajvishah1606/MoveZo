/// Decides when the driver counts as "arrived" at the pickup, and since when
/// (the start of the free wait on `DriverArrivalBanner`).
///
/// Only the trip status says so (`arrived` / `at_pickup`): a driver who is
/// merely near the pickup has not arrived, and no waiting time starts.
class PickupArrivalTracker {
  static const _arrivedStatuses = {'arrived', 'at_pickup'};

  int? _tripId;
  DateTime? _since;

  /// Returns when the driver arrived at the pickup of [tripId], or null while
  /// they have not. [serverArrivedAt] wins over the time first seen.
  DateTime? update({
    required int? tripId,
    required String? status,
    DateTime? serverArrivedAt,
    DateTime? now,
  }) {
    if (tripId != _tripId) {
      _tripId = tripId;
      _since = null;
    }
    if (!_arrivedStatuses.contains(status?.trim().toLowerCase())) {
      return _since = null;
    }
    _since ??= now ?? DateTime.now();
    return serverArrivedAt ?? _since;
  }
}
