import 'dart:convert';

class PricingPoint {
  const PricingPoint({
    required this.address,
    required this.pin,
    required this.lat,
    required this.lng,
  });

  final String address;
  final String pin;
  final double lat;
  final double lng;

  Map<String, dynamic> toJson() => {
    'address': address,
    'pin': pin,
    'lat': lat,
    'lng': lng,
  };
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
    this.type = 'instant',
    this.stops = const [],
    this.isFlex = false,
    this.otpRequired,
  });

  /// false = the customer chose no OTP at pickup and drop. null (the
  /// default, also when the choice is not offered) sends nothing, which
  /// means "with OTP" (LaunchScope.otpChoice, backend gap G-10).
  final bool? otpRequired;

  /// The value to send for the customer's OTP switch: false only when the
  /// choice is offered and the customer turned OTP off, otherwise null.
  static bool? otpFlagFor({required bool offered, required bool withOtp}) =>
      offered && !withOtp ? false : null;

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

  /// MoveZo Flex 15 (Wait & Save) quote. Sent with `wait15Minutes: false`:
  /// the legacy wait fare mode must not be combined with matched-order Flex.
  final bool isFlex;

  /// The same request, quoted for Flex 15.
  PricingEstimateRequest asFlex() => PricingEstimateRequest(
    vehicleClass: vehicleClass,
    distanceKm: distanceKm,
    pickup: pickup,
    drop: drop,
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
    receiverName: receiverName,
    receiverPhone: receiverPhone,
    note: note,
    type: type,
    stops: stops,
    isFlex: true,
    otpRequired: otpRequired,
  );

  Map<String, dynamic> toJson() => {
    'type': type,
    'vehicleClass': vehicleClass,
    'distanceKm': distanceKm,
    'pickup': pickup.toJson(),
    'drop': drop.toJson(),
    if (stops.isNotEmpty) 'stops': stops.map((stop) => stop.toJson()).toList(),
    'scheduledAt': scheduledAt.toUtc().toIso8601String(),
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
    if (otpRequired != null) ...{
      'pickupOtpRequired': otpRequired,
      'deliveryOtpRequired': otpRequired,
    },
  };

  Map<String, String> toMultipartFields() => toJson().map(
    (key, value) => MapEntry(
      key,
      value is Map || value is List ? jsonEncode(value) : value.toString(),
    ),
  );
}
