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
    this.couponAmount,
    this.couponCode,
    this.couponLabel,
    this.tripFareBeforePromo,
    this.totalBeforePromo,
    this.extraStopsCount,
    this.extraStopsFee,
    this.destinationChangeCharge,
    this.otherCharges = const [],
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

  /// Coupon savings in rupees (`promoCode.discountAmount` /
  /// `discountAmount`), null or 0 without a coupon. `total` and `tripFare`
  /// are already after it: never subtract it from them again.
  final double? couponAmount;
  final String? couponCode;

  /// `discounts[].label`, e.g. "Coupon SAVE19".
  final String? couponLabel;
  final double? tripFareBeforePromo;
  final double? totalBeforePromo;

  /// Extra-stop fee shown as its own row (`fareDetails.extraStops`, else the
  /// `extraStopCharge` breakdown item). Display only: the API already
  /// includes it in the fare, so it is never added to anything.
  final int? extraStopsCount;
  final double? extraStopsFee;

  /// Total of the mid-trip destination change charges (rupees).
  final double? destinationChangeCharge;

  /// Any other `…Charge` / `…Fee` the server sent (waiting, toll, loader…),
  /// labelled from its key.
  final List<(String, double)> otherCharges;

  bool get hasDestinationChangeCharge => (destinationChangeCharge ?? 0) > 0;

  bool get hasExtraStops => (extraStopsFee ?? 0) > 0;

  bool get hasCoupon => (couponAmount ?? 0) > 0;

  /// The trip fare to list above a coupon row, so the rows add up: the
  /// before-coupon figure when there is a coupon, else [tripFare].
  double? get tripFareForRows =>
      hasCoupon ? (tripFareBeforePromo ?? tripFare) : tripFare;

  /// [tripFareForRows] for a list that also has an extra-stops row: the fare
  /// already includes that fee, so it is taken out here.
  double? get tripFareBesideStops {
    final fare = tripFareForRows;
    final fee = extraStopsFee ?? 0;
    if (fare == null || fee <= 0 || fee > fare) return fare;
    return ((fare - fee) * 100).round() / 100;
  }

  bool get isEstimated => status?.toLowerCase() == 'estimated';

  /// True when the trip payload carried any fare figure at all.
  bool get hasAny =>
      tripFare != null ||
      movezoFee != null ||
      fareWithoutTax != null ||
      taxAmount != null ||
      total != null;

  /// "Coupon SAVE19": the server's label, else built from the code.
  String? couponRowLabel(String Function(String code) fallback) =>
      couponLabel ?? (couponCode == null ? null : fallback(couponCode!));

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
      couponAmount: _number([
        _map(pricing['promoCode'])['discountAmount'],
        pricing['discountAmount'],
        _firstDiscount(pricing)?['amount'],
      ]),
      couponCode: _text([_map(pricing['promoCode'])['code']]),
      couponLabel: _text([_firstDiscount(pricing)?['label']]),
      tripFareBeforePromo: _number([pricing['tripFareBeforePromo']]),
      totalBeforePromo: _number([pricing['totalFareBeforePromo']]),
      extraStopsCount: _number([_map(pricing['extraStops'])['count']])?.toInt(),
      extraStopsFee: _number([
        _map(pricing['extraStops'])['totalFee'],
        _extraStopItem(pricing)?['amount'],
      ]),
      destinationChangeCharge: _number([
        pricing['destinationChangeCharge'],
        _map(pricing['destinationChange'])['totalCharge'],
        _itemAmount(pricing, 'destinationChangeCharge'),
      ]),
      otherCharges: _otherCharges(pricing),
    );
  }

  /// These have a row of their own.
  static const _listedCharges = {
    'movezoFee',
    'platformFee',
    'convenienceFee',
    'distanceCharge',
    'destinationChangeCharge',
    'extraStopCharge',
  };

  /// "waitingCharge" → ("Waiting Charge", amount), for amounts above 0.
  static List<(String, double)> _otherCharges(Map<String, dynamic> pricing) {
    final charges = {..._map(pricing['breakdown']), ...pricing};
    return [
      for (final MapEntry(:key, :value) in charges.entries)
        if (value is num &&
            value > 0 &&
            !_listedCharges.contains(key) &&
            RegExp(r'(Charges?|Fees?)$').hasMatch(key))
          (
            key
                .replaceAllMapped(RegExp('[A-Z]'), (match) => ' ${match[0]}')
                .replaceFirstMapped(
                  RegExp('^.'),
                  (match) => match[0]!.toUpperCase(),
                ),
            value.toDouble(),
          ),
    ];
  }

  /// The `extraStopCharge` line of `breakdown.items[]`.
  static Map<String, dynamic>? _extraStopItem(Map<String, dynamic> pricing) =>
      _item(pricing, 'extraStopCharge');

  static dynamic _itemAmount(Map<String, dynamic> pricing, String code) =>
      _item(pricing, code)?['amount'];

  static Map<String, dynamic>? _item(
    Map<String, dynamic> pricing,
    String code,
  ) {
    final items = _map(pricing['breakdown'])['items'];
    if (items is! List) return null;
    for (final item in items) {
      final map = _map(item);
      if (map['code']?.toString() == code) return map;
    }
    return null;
  }

  /// The coupon line of `discounts[]` (`code: promo_code`), else the first.
  static Map<String, dynamic>? _firstDiscount(Map<String, dynamic> pricing) {
    final list = pricing['discounts'];
    if (list is! List) return null;
    final items = [
      for (final item in list)
        if (item is Map) _map(item),
    ];
    return items
            .where((item) => item['code']?.toString() == 'promo_code')
            .firstOrNull ??
        items.firstOrNull;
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
