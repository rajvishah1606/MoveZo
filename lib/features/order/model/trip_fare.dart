/// Fare figures from the trip API (`GET /trips/{id}` → `fareDetails`).
///
/// ```json
/// "fareDetails": {"status": "estimated", "tripFare": 124.81,
///   "movezoFee": 5.25, "fareWithoutTax": 130.06,
///   "tax": {"type": "GST", "amount": 0.94, "ratePercent": 18,
///           "cgst": 0.47, "sgst": 0.47, "igst": 0},
///   "totalFare": 131}
/// ```
/// Older payloads use `pricing` / `fare` / `fareBreakdown` with `total`,
/// `totalAmount`, `subTotal` or a numeric `tax`/`gst`; those still parse.
/// Missing values stay null so screens hide or mark them instead of
/// inventing amounts.
class TripFare {
  const TripFare({
    this.tripFare,
    this.movezoFee,
    this.fareWithoutTax,
    this.taxType,
    this.taxRatePercent,
    this.taxAmount,
    this.cgst,
    this.sgst,
    this.igst,
    this.total,
    this.status,
  });

  final double? tripFare;
  final double? movezoFee;
  final double? fareWithoutTax;

  /// e.g. `GST`.
  final String? taxType;
  final double? taxRatePercent;
  final double? taxAmount;
  final double? cgst;
  final double? sgst;
  final double? igst;
  final double? total;

  /// `estimated` until the backend finalises the fare.
  final String? status;

  bool get isEstimated => status?.toLowerCase() == 'estimated';

  /// True when the trip payload carried any fare figure at all.
  bool get hasAny =>
      tripFare != null ||
      movezoFee != null ||
      fareWithoutTax != null ||
      taxAmount != null ||
      total != null;

  /// The fare object of a trip payload (`fareDetails` first).
  static Map<String, dynamic> pricingOf(Map<String, dynamic> trip) => _firstMap(
    [trip['fareDetails'], trip['pricing'], trip['fare'], trip['fareBreakdown']],
  );

  factory TripFare.fromTrip(Map<String, dynamic> trip) {
    final pricing = pricingOf(trip);
    if (pricing.isNotEmpty && pricing['available'] == false) {
      return const TripFare();
    }
    final rawTax = pricing['tax'];
    final tax = _map(rawTax);
    return TripFare(
      tripFare: _number([pricing['tripFare'], pricing['baseFare']]),
      movezoFee: _number([
        pricing['movezoFee'],
        pricing['platformFee'],
        pricing['convenienceFee'],
      ]),
      fareWithoutTax: _number([pricing['fareWithoutTax'], pricing['subTotal']]),
      taxType: _text([tax['type']]),
      taxRatePercent: _number([tax['ratePercent'], tax['rate']]),
      taxAmount: _number([
        tax['amount'],
        if (rawTax is! Map) rawTax,
        pricing['gst'],
        pricing['serviceTax'],
      ]),
      cgst: _number([tax['cgst']]),
      sgst: _number([tax['sgst']]),
      igst: _number([tax['igst']]),
      total: _number([
        pricing['totalFare'],
        pricing['totalAmount'],
        pricing['total'],
        pricing['payableAmount'],
        trip['totalFare'],
        trip['totalAmount'],
        trip['amount'],
      ]),
      status: _text([pricing['status']]),
    );
  }

  static double? _number(List<dynamic> values) {
    for (final value in values) {
      if (value is num) return value.toDouble();
      if (value is String) {
        final parsed = double.tryParse(value.trim());
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  static String? _text(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return null;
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
}

/// A pickup or drop contact from the trip API's `contacts` block:
/// `"contacts": {"pickup": {"available": false, "name": null, "phone": null},
/// "drop": {"available": true, "name": "Rajvi Shah", "phone": "98…"}}`.
class TripContact {
  const TripContact({this.name, this.phone});

  final String? name;
  final String? phone;

  bool get isEmpty => name == null && phone == null;

  /// [side] is `pickup` or `drop`. `available: false` means no contact.
  factory TripContact.fromTrip(Map<String, dynamic> trip, String side) {
    final contacts = TripFare._map(trip['contacts']);
    final contact = TripFare._map(
      contacts[side] ?? (side == 'drop' ? contacts['dropoff'] : null),
    );
    if (contact.isEmpty || contact['available'] == false) {
      return const TripContact();
    }
    return TripContact(
      name: TripFare._text([contact['fullName'], contact['name']]),
      phone: TripFare._text([contact['phone'], contact['phoneNumber']]),
    );
  }
}
