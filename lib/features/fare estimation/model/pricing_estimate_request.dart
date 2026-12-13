import 'dart:convert';

class PricingPoint {
  const PricingPoint({
    required this.address,
    required this.pin,
    required this.lat,
    required this.lng,
    this.action,
    this.receiverName = '',
    this.receiverPhone = '',
    this.floor = '',
    this.instructions = '',
  });

  final String address;
  final String pin;
  final double lat;
  final double lng;

  /// `pickup` or `drop` for an intermediate stop; null for
  /// the trip's own pickup and drop.
  final String? action;

  /// An intermediate stop's own contact and directions.
  final String receiverName;
  final String receiverPhone;
  final String floor;
  final String instructions;

  Map<String, dynamic> toJson() => {
    'address': address,
    'pin': pin,
    'lat': lat,
    'lng': lng,
    'action': ?action,
    if (floor.isNotEmpty) 'floor': floor,
    if (instructions.isNotEmpty) 'stopInstructions': instructions,
  };

  /// As an entry of `stops`, where the server requires `contactName` and a
  /// 10-digit `contactNumber`. Both are optional in the app, so a blank one
  /// takes the trip receiver's.
  Map<String, dynamic> toStopJson({
    required String fallbackName,
    required String fallbackPhone,
  }) {
    final phone = (receiverPhone.isEmpty ? fallbackPhone : receiverPhone)
        .replaceAll(RegExp(r'\D'), '');
    return {
      ...toJson(),
      'contactName': receiverName.isEmpty ? fallbackName : receiverName,
      // Without the country code.
      'contactNumber': phone.length > 10
          ? phone.substring(phone.length - 10)
          : phone,
    };
  }
}

class PricingEstimateRequest {
  const PricingEstimateRequest({
    required this.vehicleClass,
    required this.distanceKm,
    required this.pickup,
    required this.drop,
    required this.scheduledAt,
    required this.weightKg,
    required this.goodsType,
    required this.fragileItems,
    //required this.shipmentMediaUrls,
    required this.ecoDelivery,
    required this.smartReturnSaver,
    required this.pickupFlexibilityHours,
    required this.capacityShare,
    required this.loaderCount,
    required this.protectShipment,
    required this.termsAccepted,
    required this.toll,
    required this.flexibleReturn,
    this.receiverName = '',
    this.receiverPhone = '',
    this.note = '',
    this.type = instantType,
    this.stops = const [],
    this.isFlex = false,
    this.promoCode = '',
    this.parcelSize = '',
  });

  /// `type` of a booking that is picked up right away.
  static const instantType = 'instant';

  /// `type` of a booking with a chosen pickup date and time (the Schedule
  /// choice); its `scheduledAt` is that slot.
  static const scheduleType = 'scheduled';

  final String type;
  final String vehicleClass;
  final double distanceKm;
  final PricingPoint pickup;
  final PricingPoint drop;

  /// Ordered intermediate stops between [pickup] and the final [drop].
  final List<PricingPoint> stops;
  final DateTime scheduledAt;
  final double weightKg;
  final String goodsType;
  final bool fragileItems;
  //final List<String> shipmentMediaUrls;
  final bool ecoDelivery;
  final bool smartReturnSaver;
  final int pickupFlexibilityHours;
  final bool capacityShare;
  final int loaderCount;
  final bool protectShipment;
  final bool termsAccepted;
  final double toll;
  final bool flexibleReturn;
  final String receiverName;
  final String receiverPhone;
  final String note;

  /// Admin promo code typed by the customer. The backend validates it and
  /// returns the discounted vehicle totals; the app never works out the
  /// discount itself.
  final String promoCode;

  /// `small` or `medium`: the Flex 15 parcel size (empty for a normal order).
  final String parcelSize;

  /// MoveZo Flex 15 (Wait & Save) quote. Sent with `wait15Minutes: false`:
  /// the legacy wait fare mode must not be combined with matched-order Flex.
  final bool isFlex;

  /// The same request with [code] as its promo code (empty removes it).
  PricingEstimateRequest withPromoCode(String code) => _copy(promoCode: code);

  /// The same request, quoted for Flex 15.
  /// Flex needs a parcel size (`small` / `medium`); until the customer can
  /// choose one it follows the weight: up to 5 kg is small, above is medium.
  PricingEstimateRequest asFlex() => _copy(
    isFlex: true,
    parcelSize: parcelSize.isNotEmpty
        ? parcelSize
        : (weightKg <= 5 ? 'small' : 'medium'),
  );

  /// The same request with a new pickup, drop or stops (and receiver) and the
  /// matching route [distanceKm], for re-pricing an edited trip.
  PricingEstimateRequest withRoute({
    PricingPoint? pickup,
    PricingPoint? drop,
    List<PricingPoint>? stops,
    String? receiverName,
    String? receiverPhone,
    required double distanceKm,
  }) => _copy(
    pickup: pickup,
    drop: drop,
    stops: stops,
    receiverName: receiverName,
    receiverPhone: receiverPhone,
    distanceKm: distanceKm,
  );

  PricingEstimateRequest _copy({
    bool? isFlex,
    String? promoCode,
    String? parcelSize,
    PricingPoint? pickup,
    PricingPoint? drop,
    List<PricingPoint>? stops,
    String? receiverName,
    String? receiverPhone,
    double? distanceKm,
  }) => PricingEstimateRequest(
    vehicleClass: vehicleClass,
    distanceKm: distanceKm ?? this.distanceKm,
    pickup: pickup ?? this.pickup,
    drop: drop ?? this.drop,
    scheduledAt: scheduledAt,
    weightKg: weightKg,
    goodsType: goodsType,
    fragileItems: fragileItems,
    ecoDelivery: ecoDelivery,
    smartReturnSaver: smartReturnSaver,
    pickupFlexibilityHours: pickupFlexibilityHours,
    capacityShare: capacityShare,
    loaderCount: loaderCount,
    protectShipment: protectShipment,
    termsAccepted: termsAccepted,
    toll: toll,
    flexibleReturn: flexibleReturn,
    receiverName: receiverName ?? this.receiverName,
    receiverPhone: receiverPhone ?? this.receiverPhone,
    note: note,
    type: type,
    stops: stops ?? this.stops,
    isFlex: isFlex ?? this.isFlex,
    promoCode: promoCode ?? this.promoCode,
    parcelSize: parcelSize ?? this.parcelSize,
  );

  /// [time] in Indian Standard Time with its offset
  /// (`2026-12-04T12:00:00+05:30` for a 12 PM pickup), whatever the phone's
  /// own timezone. It is the same moment as the UTC form.
  static String localIso(DateTime time) {
    final ist = time.toUtc().add(const Duration(hours: 5, minutes: 30));
    String two(int value) => value.toString().padLeft(2, '0');
    return '${ist.year.toString().padLeft(4, '0')}-${two(ist.month)}-'
        '${two(ist.day)}T${two(ist.hour)}:${two(ist.minute)}:'
        '${two(ist.second)}+05:30';
  }

  Map<String, dynamic> toJson() => {
    'type': type,
    'vehicleClass': vehicleClass,
    'distanceKm': distanceKm,
    'pickup': pickup.toJson(),
    'drop': drop.toJson(),
    if (stops.isNotEmpty)
      'stops': [
        for (final stop in stops)
          stop.toStopJson(
            fallbackName: receiverName,
            fallbackPhone: receiverPhone,
          ),
      ],
    'scheduledAt': localIso(scheduledAt),
    'weightKg': weightKg,
    'goodsType': goodsType,
    'fragileItems': fragileItems,
    //'shipmentMediaUrls': shipmentMediaUrls,
    'ecoDelivery': ecoDelivery,
    'smartReturnSaver': smartReturnSaver,
    'pickupFlexibilityHours': pickupFlexibilityHours,
    'capacityShare': capacityShare,
    'loaderCount': loaderCount,
    'protectShipment': protectShipment,
    'termsAccepted': termsAccepted,
    'toll': toll,
    'flexibleReturn': flexibleReturn,
    'receiverName': receiverName,
    'receiverPhone': receiverPhone,
    'note': note,
    'pickupPin': pickup.pin,
    'dropPin': drop.pin,
    if (isFlex) ...{'isFlex': true, 'wait15Minutes': false},
    if (promoCode.trim().isNotEmpty) 'promoCode': promoCode.trim(),
    if (parcelSize.isNotEmpty) 'parcelSize': parcelSize,
  };

  Map<String, String> toMultipartFields() => toJson().map(
    (key, value) => MapEntry(
      key,
      value is Map || value is List ? jsonEncode(value) : value.toString(),
    ),
  );
}
