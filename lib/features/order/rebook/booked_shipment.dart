import '../model/order_reference.dart';
import 'booking_memory.dart';

/// What was booked for [trip]: the copy kept on this phone, else the server's
/// load. The trip API leaves out goods, weight and loaders, and the live
/// booking is gone once the app is closed. Empty when neither is available.
Future<List<Map<String, dynamic>>> loadBookedShipment(
  String loadId, {
  required Future<Map<String, dynamic>?> Function(String loadId) fetchLoad,
  Map<String, dynamic>? trip,
}) async {
  final remembered = await BookingMemory.byLoadId({loadId});
  // Booked on this phone: complete, and works without a connection.
  if (remembered != null && _isSameRoute(remembered, trip)) return [remembered];
  final load = await fetchLoad(loadId);
  return [if (load != null && _isSameRoute(load, trip)) load];
}

/// The load id of a trip payload, or null. `GET /trips/{id}` has none, but its
/// Order ID is the load's: `ORD-529` is load 529.
String? loadIdOf(Map<String, dynamic>? trip) {
  if (trip == null) return null;
  final root = _root(trip);
  final load = root['load'];
  final id = root['loadId'] ?? (load is Map ? load['id'] : null);
  final text = id?.toString() ?? '';
  if (text.isNotEmpty) return text;
  final reference = orderReferenceIn(root) ?? '';
  return RegExp(r'^ORD-0*(\d+)$').firstMatch(reference)?.group(1);
}

/// The load id of [trip] for an action on the booking, such as cancelling it.
/// One read from the Order ID is only returned when the server's load has the
/// same route.
Future<String?> confirmedLoadIdOf(
  Map<String, dynamic>? trip, {
  required Future<Map<String, dynamic>?> Function(String loadId) fetchLoad,
}) async {
  final id = loadIdOf(trip);
  if (id == null) return null;
  final load = await fetchLoad(id);
  return load != null && _isSameRoute(load, trip) ? id : null;
}

Map<dynamic, dynamic> _root(Map<String, dynamic> trip) {
  final nested = trip['trip'] ?? trip['data'];
  return nested is Map ? nested : trip;
}

/// Guards against a load id that is not this trip's: one end must be the same
/// place (the other may have been changed since). True when either has no
/// coordinates to compare.
bool _isSameRoute(Map<String, dynamic> booked, Map<String, dynamic>? trip) {
  if (trip == null) return true;
  final root = _root(trip);
  bool? near(String end) {
    final a = booked[end];
    final b = root[end];
    if (a is! Map || b is! Map) return null;
    final (aLat, aLng, bLat, bLng) = (a['lat'], a['lng'], b['lat'], b['lng']);
    if (aLat is! num || aLng is! num || bLat is! num || bLng is! num) {
      return null;
    }
    return (aLat - bLat).abs() < 0.0005 && (aLng - bLng).abs() < 0.0005;
  }

  final ends = [near('pickup'), near('drop')].nonNulls;
  return ends.isEmpty || ends.contains(true);
}
