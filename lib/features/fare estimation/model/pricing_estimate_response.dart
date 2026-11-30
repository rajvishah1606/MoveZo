import '../../../core/utils/image_url_resolver.dart';

class PricingEstimateResponse {
  const PricingEstimateResponse({
    required this.estimateId,
    required this.type,
    required this.distanceKm,
    required this.currency,
    required this.route,
    required this.shipment,
    required this.options,
    required this.vehicles,
    this.validUntil,
  });

  final String estimateId;
  final String type;
  final double distanceKm;
  final String currency;
  final PricingRoute route;
  final PricingShipment shipment;
  final PricingOptions options;
  final List<VehicleQuote> vehicles;
  final DateTime? validUntil;

  factory PricingEstimateResponse.fromApi(dynamic response) {
    final root = _map(response);
    final data = _map(root['data']).isNotEmpty ? _map(root['data']) : root;
    return PricingEstimateResponse(
      estimateId: _string(data['estimateId']),
      type: _string(data['type']),
      distanceKm: _double(data['distanceKm']),
      currency: _string(data['currency'], fallback: 'INR'),
      route: PricingRoute.fromJson(_map(data['route'])),
      shipment: PricingShipment.fromJson(_map(data['shipment'])),
      options: PricingOptions.fromJson(_map(data['options'])),
      vehicles: _list(data['vehicles'])
          .map((item) => VehicleQuote.fromJson(_map(item)))
          .where((vehicle) => vehicle.vehicleClass.isNotEmpty)
          .toList(growable: false),
      validUntil: DateTime.tryParse(_string(data['validUntil'])),
    );
  }

  PricingEstimateResponse copyWith({PricingRoute? route}) =>
      PricingEstimateResponse(
        estimateId: estimateId,
        type: type,
        distanceKm: distanceKm,
        currency: currency,
        route: route ?? this.route,
        shipment: shipment,
        options: options,
        vehicles: vehicles,
        validUntil: validUntil,
      );
}

class PricingRoute {
  const PricingRoute({
    required this.pickup,
    required this.stops,
    required this.drop,
    required this.estimatedDistanceKm,
    this.scheduledAt,
  });

  final PricingLocation pickup;
  final List<PricingLocation> stops;
  final PricingLocation drop;
  final double estimatedDistanceKm;
  final DateTime? scheduledAt;

  factory PricingRoute.fromJson(Map<String, dynamic> json) => PricingRoute(
    pickup: PricingLocation.fromJson(_map(json['pickup'])),
    stops: _list(json['stops'])
        .map((item) => PricingLocation.fromJson(_map(item)))
        .toList(growable: false),
    drop: PricingLocation.fromJson(_map(json['drop'])),
    estimatedDistanceKm: _double(json['estimatedDistanceKm']),
    scheduledAt: DateTime.tryParse(_string(json['scheduledAt'])),
  );

  PricingRoute copyWith({List<PricingLocation>? stops}) => PricingRoute(
    pickup: pickup,
    stops: stops ?? this.stops,
    drop: drop,
    estimatedDistanceKm: estimatedDistanceKm,
    scheduledAt: scheduledAt,
  );
}

class PricingShipment {
  const PricingShipment({
    required this.weightKg,
    required this.goodsType,
    required this.fragileItems,
    required this.mediaUrls,
  });

  final double weightKg;
  final String goodsType;
  final bool fragileItems;
  final List<String> mediaUrls;

  factory PricingShipment.fromJson(Map<String, dynamic> json) =>
      PricingShipment(
        weightKg: _double(json['weightKg']),
        goodsType: _string(json['goodsType']),
        fragileItems: json['fragileItems'] == true,
        mediaUrls: _list(json['mediaUrls'])
            .map((item) => ImageUrlResolver.resolve(item.toString()))
            .toList(growable: false),
      );
}

class PricingLocation {
  const PricingLocation({
    required this.address,
    required this.pin,
    required this.lat,
    required this.lng,
  });

  final String address;
  final String pin;
  final double lat;
  final double lng;

  factory PricingLocation.fromJson(Map<String, dynamic> json) =>
      PricingLocation(
        address: _string(json['address']),
        pin: _string(json['pin']),
        lat: _double(json['lat']),
        lng: _double(json['lng']),
      );
}

class PricingOptions {
  const PricingOptions({
    required this.ecoDelivery,
    required this.smartReturnSaver,
    required this.pickupFlexibilityHours,
    required this.capacityShare,
    required this.loaderCount,
    required this.protectShipment,
    required this.termsAccepted,
  });

  final bool ecoDelivery;
  final bool smartReturnSaver;
  final int pickupFlexibilityHours;
  final bool capacityShare;
  final int loaderCount;
  final bool protectShipment;
  final bool termsAccepted;

  factory PricingOptions.fromJson(Map<String, dynamic> json) => PricingOptions(
    ecoDelivery: json['ecoDelivery'] == true,
    smartReturnSaver: json['smartReturnSaver'] == true,
    pickupFlexibilityHours: _int(json['pickupFlexibilityHours']),
    capacityShare: json['capacityShare'] == true,
    loaderCount: _int(json['loaderCount']),
    protectShipment: json['protectShipment'] == true,
    termsAccepted: json['termsAccepted'] == true,
  );
}

class VehicleQuote {
  const VehicleQuote({
    required this.estimateId,
    required this.vehicleClass,
    required this.selected,
    required this.currency,
    required this.total,
    required this.savings,
    required this.breakdown,
    this.imageUrl = '',
    this.etaMinutes,
    this.availableDrivers,
    this.driverAvailable,
  });

  final String estimateId;
  final String vehicleClass;
  final bool selected;
  final String currency;
  final double total;
  final VehicleSavings savings;
  final FareBreakdown breakdown;

  /// Vehicle artwork from the API's `imageUrl`, resolved to a full URL
  /// (empty when the API sends none).
  final String imageUrl;

  /// Nearest driver's ETA to pickup, when the backend supplies it.
  final int? etaMinutes;

  /// Drivers of this class near pickup, when the backend supplies it.
  final int? availableDrivers;
  final bool? driverAvailable;

  /// True only when the backend says no driver of this class is nearby.
  bool get hasNoDriversNearby =>
      driverAvailable == false || availableDrivers == 0;

  factory VehicleQuote.fromJson(Map<String, dynamic> json) => VehicleQuote(
    estimateId: _string(json['estimateId']),
    vehicleClass: _string(json['vehicleClass']),
    selected: json['selected'] == true,
    currency: _string(json['currency'], fallback: 'INR'),
    total: _double(json['total']),
    savings: VehicleSavings.fromJson(_map(json['savings'])),
    breakdown: FareBreakdown.fromJson(_map(json['breakdown'])),
    imageUrl: ImageUrlResolver.resolve(_string(json['imageUrl'])),
    etaMinutes: _optionalInt(
      json['nearestDriverEtaMinutes'] ??
          json['etaMinutes'] ??
          json['driverEtaMinutes'],
    ),
    availableDrivers: _optionalInt(
      json['availableDrivers'] ??
          json['driversNearby'] ??
          json['nearbyDriverCount'],
    ),
    driverAvailable: json['driverAvailable'] is bool
        ? json['driverAvailable'] as bool
        : null,
  );
}

class VehicleSavings {
  const VehicleSavings({
    required this.withoutSavings,
    required this.withSmartSaver,
    required this.youSave,
    required this.smartReturnDiscount,
    required this.capacityShareDiscount,
    required this.ecoDeliveryDiscount,
  });

  final double withoutSavings;
  final double withSmartSaver;
  final double youSave;
  final double smartReturnDiscount;
  final double capacityShareDiscount;
  final double ecoDeliveryDiscount;

  factory VehicleSavings.fromJson(Map<String, dynamic> json) => VehicleSavings(
    withoutSavings: _double(json['withoutSavings']),
    withSmartSaver: _double(json['withSmartSaver']),
    youSave: _double(json['youSave']),
    smartReturnDiscount: _double(json['smartReturnDiscount']),
    capacityShareDiscount: _double(json['capacityShareDiscount']),
    ecoDeliveryDiscount: _double(json['ecoDeliveryDiscount']),
  );
}

class FareBreakdown {
  const FareBreakdown({
    required this.baseFare,
    required this.distanceFare,
    required this.fuel,
    required this.toll,
    required this.commission,
    required this.weightCharge,
    required this.goodsHandlingCharge,
    required this.fragileHandlingCharge,
    required this.loaderCharge,
    required this.loaderUnitRate,
    required this.protectionCharge,
    required this.returnCredit,
    required this.discounts,
    this.launchOffer,
  });

  final double baseFare;
  final double distanceFare;
  final double fuel;
  final double toll;
  final double commission;
  final double weightCharge;
  final double goodsHandlingCharge;
  final double fragileHandlingCharge;
  final double loaderCharge;
  final double loaderUnitRate;
  final double protectionCharge;
  final double returnCredit;
  final FareDiscounts discounts;

  /// Present when the quote says anything about the Launch Offer.
  final LaunchOfferInfo? launchOffer;

  factory FareBreakdown.fromJson(Map<String, dynamic> json) => FareBreakdown(
    baseFare: _double(json['baseFare']),
    distanceFare: _double(json['distanceFare']),
    fuel: _double(json['fuel']),
    toll: _double(json['toll']),
    commission: _double(json['commission']),
    weightCharge: _double(json['weightCharge']),
    goodsHandlingCharge: _double(json['goodsHandlingCharge']),
    fragileHandlingCharge: _double(json['fragileHandlingCharge']),
    loaderCharge: _double(json['loaderCharge']),
    loaderUnitRate: _double(json['loaderUnitRate']),
    protectionCharge: _double(json['protectionCharge']),
    returnCredit: _double(json['returnCredit']),
    discounts: FareDiscounts.fromJson(_map(json['discounts'])),
    launchOffer: LaunchOfferInfo.fromJson(
      json['launchOffer'] ?? _map(json['rideFare'])['launchOffer'],
    ),
  );
}

class FareDiscounts {
  const FareDiscounts({
    required this.smartReturn,
    required this.capacityShare,
    required this.ecoDelivery,
    this.launchOffer = 0,
  });

  final double smartReturn;
  final double capacityShare;
  final double ecoDelivery;

  /// Launch Offer rupees off this quote (`breakdown.discounts.launchOffer`).
  final double launchOffer;

  factory FareDiscounts.fromJson(Map<String, dynamic> json) => FareDiscounts(
    smartReturn: _double(json['smartReturn']),
    capacityShare: _double(json['capacityShare']),
    ecoDelivery: _double(json['ecoDelivery']),
    launchOffer: _double(json['launchOffer']),
  );
}

/// The Launch Offer on a quote (`breakdown.launchOffer`): owner rule 28 Nov,
/// 20% off the first 3 completed bookings, capped per vehicle, not trucks.
/// The server decides eligibility and the amount; the app only shows it.
class LaunchOfferInfo {
  const LaunchOfferInfo({
    required this.eligible,
    required this.applied,
    required this.completedOrders,
    required this.orderLimit,
    required this.percent,
    required this.discount,
  });

  final bool eligible;
  final bool applied;
  final int completedOrders;
  final int orderLimit;
  final double percent;

  /// Rupees off this booking.
  final double discount;

  /// Launch-offer bookings left after this one is completed.
  int get bookingsLeft =>
      (orderLimit - completedOrders).clamp(0, orderLimit).toInt();

  static LaunchOfferInfo? fromJson(dynamic value) {
    final json = _map(value);
    if (json.isEmpty) return null;
    final paise = _double(json['discountPaise']);
    return LaunchOfferInfo(
      eligible: json['eligibleAtQuote'] == true,
      applied: json['applied'] == true,
      completedOrders: _double(json['completedOrderCount']).toInt(),
      orderLimit: _double(json['completedOrderLimit']).toInt(),
      percent: _double(json['discountPercent']),
      discount: paise > 0 ? paise / 100 : _double(json['discount']),
    );
  }
}

Map<String, dynamic> _map(dynamic value) => value is Map
    ? value.map((key, value) => MapEntry(key.toString(), value))
    : <String, dynamic>{};
List<dynamic> _list(dynamic value) => value is List ? value : const [];
String _string(dynamic value, {String fallback = ''}) {
  final text = value?.toString() ?? '';
  return text.isEmpty ? fallback : text;
}

double _double(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
int? _optionalInt(dynamic value) => value == null
    ? null
    : value is num
    ? value.round()
    : num.tryParse('$value')?.round();
int _int(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;
