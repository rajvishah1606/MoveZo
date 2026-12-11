/// The server's own Order ID (e.g. `ORD-66`) in a trip, load or booking
/// payload, or null. The app never builds one from a trip or load id.
String? orderReferenceIn(Map<dynamic, dynamic>? data) {
  if (data == null) return null;
  for (final source in [data, data['load'], data['booking']]) {
    if (source is! Map) continue;
    for (final key in const [
      'bookingReference',
      'orderNumber',
      'bookingNumber',
      'loadNumber',
      'referenceNumber',
      'displayId',
    ]) {
      final value = source[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
  }
  return null;
}
