/// Per-vehicle values from the published Pricing, Fares and Charges Policy
/// (C-06 v1.3: clause 2.1 free waiting, clause 4 extra stops). The API does
/// not send them, so keep this table in step with the policy.
class VehiclePolicy {
  const VehiclePolicy._();

  /// Intermediate stops the load API accepts, whatever the vehicle.
  static const int apiMaxExtraStops = 4;

  /// Free waiting minutes at pickup and at drop, or null for an unknown
  /// vehicle class.
  static int? freeWaitingMinutes(String? vehicleClass) =>
      _rules(vehicleClass)?.freeMinutes;

  /// Intermediate stops allowed between pickup and drop, never more than the
  /// API accepts. Null for an unknown vehicle class (the server decides).
  static int? maxExtraStops(String? vehicleClass) {
    final stops = _rules(vehicleClass)?.extraStops;
    if (stops == null) return null;
    return stops < apiMaxExtraStops ? stops : apiMaxExtraStops;
  }

  static ({int freeMinutes, int extraStops})? _rules(String? vehicleClass) {
    final value = vehicleClass?.trim().toLowerCase() ?? '';
    bool has(String word) => value.contains(word);
    if (has('two_wheeler') || has('scooter') || has('bicycle')) {
      return (freeMinutes: 10, extraStops: 3);
    }
    if (has('three_wheeler')) return (freeMinutes: 15, extraStops: 3);
    if (has('tata_ace')) return (freeMinutes: 20, extraStops: 5);
    if (has('pickup')) return (freeMinutes: 25, extraStops: 5);
    if (has('17ft')) return (freeMinutes: 60, extraStops: 2);
    if (has('14ft') || has('eicher')) return (freeMinutes: 45, extraStops: 2);
    if (has('truck')) return (freeMinutes: 45, extraStops: 2);
    return null;
  }
}
