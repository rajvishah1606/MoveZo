import '../../../core/utils/image_url_resolver.dart';

class HomeTimeSlot {
  const HomeTimeSlot({required this.code, required this.label});

  final String code;
  final String label;

  factory HomeTimeSlot.fromJson(Map<String, dynamic> json) => HomeTimeSlot(
    code: json['code']?.toString() ?? '',
    label: json['label']?.toString() ?? '',
  );
}

class HomeInventoryOption {
  const HomeInventoryOption({
    required this.code,
    required this.name,
    required this.description,
  });

  final String code;
  final String name;
  final String description;

  factory HomeInventoryOption.fromJson(Map<String, dynamic> json) =>
      HomeInventoryOption(
        code: json['code']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
      );
}

class HomeShiftingLocation {
  const HomeShiftingLocation({
    required this.address,
    required this.latitude,
    required this.longitude,
    this.houseNumber = '',
    this.society = '',
    this.savedAddressId,
  });

  final String address;
  final String houseNumber;
  final String society;
  final double latitude;
  final double longitude;
  final String? savedAddressId;

  String get displayAddress => [
    houseNumber.trim(),
    society.trim(),
    address.trim(),
  ].where((part) => part.isNotEmpty).join(', ');

  Map<String, dynamic> toJson() => {
    'address': address,
    if (houseNumber.trim().isNotEmpty) 'houseNumber': houseNumber.trim(),
    if (society.trim().isNotEmpty) 'society': society.trim(),
    'latitude': latitude,
    'longitude': longitude,
    if (savedAddressId?.isNotEmpty == true) 'savedAddressId': savedAddressId,
  };
}

class HomeVehicleOption {
  const HomeVehicleOption({
    required this.vehicleClass,
    required this.name,
    required this.eligible,
    required this.recommended,
    this.estimatedFare,
    this.imageUrl = '',
  });

  final String vehicleClass;
  final String name;
  final bool eligible;
  final bool recommended;
  final double? estimatedFare;

  /// Vehicle artwork from the API's `imageUrl`, resolved to a full URL.
  final String imageUrl;

  factory HomeVehicleOption.fromJson(Map<String, dynamic> json) =>
      HomeVehicleOption(
        vehicleClass: json['vehicleClass']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        eligible: json['eligible'] == true,
        recommended: json['recommended'] == true,
        estimatedFare: (json['estimatedFare'] as num?)?.toDouble(),
        imageUrl: ImageUrlResolver.resolve(json['imageUrl']?.toString()),
      );
}

class HomeShiftingOptions {
  const HomeShiftingOptions({
    required this.recommendedVehicleClass,
    required this.requiredLabourCount,
    required this.vehicleOptions,
    required this.estimatedTotal,
    required this.breakdown,
  });

  final String recommendedVehicleClass;
  final int requiredLabourCount;
  final List<HomeVehicleOption> vehicleOptions;
  final double estimatedTotal;
  final Map<String, double> breakdown;

  factory HomeShiftingOptions.fromJson(Map<String, dynamic> json) {
    final rawVehicles = json['vehicleOptions'];
    final rawBreakdown = json['breakdown'];
    return HomeShiftingOptions(
      recommendedVehicleClass:
          json['recommendedVehicleClass']?.toString() ?? '',
      requiredLabourCount: (json['requiredLabourCount'] as num?)?.toInt() ?? 0,
      vehicleOptions: rawVehicles is List
          ? rawVehicles
                .whereType<Map>()
                .map(
                  (item) => HomeVehicleOption.fromJson(
                    item.map((key, value) => MapEntry(key.toString(), value)),
                  ),
                )
                .toList()
          : const [],
      estimatedTotal: (json['estimatedTotal'] as num?)?.toDouble() ?? 0,
      breakdown: rawBreakdown is Map
          ? rawBreakdown.map(
              (key, value) =>
                  MapEntry(key.toString(), value is num ? value.toDouble() : 0),
            )
          : const {},
    );
  }
}

class HomeQuoteOptions {
  const HomeQuoteOptions({
    required this.currency,
    required this.instantAvailable,
    required this.instantRecommended,
    required this.instantAmount,
    required this.instantTags,
    required this.biddingAvailable,
    required this.biddingTags,
  });

  final String currency;
  final bool instantAvailable;
  final bool instantRecommended;
  final double instantAmount;
  final List<String> instantTags;
  final bool biddingAvailable;
  final List<String> biddingTags;

  factory HomeQuoteOptions.fromJson(Map<String, dynamic> json) {
    final instant = _map(json['instantPrice']);
    final bidding = _map(json['moverBidding']);
    return HomeQuoteOptions(
      currency: json['currency']?.toString() ?? 'INR',
      instantAvailable: instant['available'] == true,
      instantRecommended: instant['recommended'] == true,
      instantAmount: (instant['amount'] as num?)?.toDouble() ?? 0,
      instantTags: _strings(instant['tags']),
      biddingAvailable: bidding['available'] == true,
      biddingTags: _strings(bidding['tags']),
    );
  }
}

class HomeMoverBid {
  const HomeMoverBid({
    required this.id,
    required this.moverName,
    required this.amount,
    required this.currency,
    required this.etaMinutes,
    required this.labourCount,
    required this.badges,
  });

  final String id;
  final String moverName;
  final double amount;
  final String currency;
  final int etaMinutes;
  final int labourCount;
  final List<String> badges;

  factory HomeMoverBid.fromJson(Map<String, dynamic> json) => HomeMoverBid(
    id: json['id']?.toString() ?? '',
    moverName: _map(json['mover'])['name']?.toString() ?? 'Mover',
    amount: (json['amount'] as num?)?.toDouble() ?? 0,
    currency: json['currency']?.toString() ?? 'INR',
    etaMinutes: (json['etaMinutes'] as num?)?.toInt() ?? 0,
    labourCount: (json['labourCount'] as num?)?.toInt() ?? 0,
    badges: _strings(json['badges']),
  );
}

Map<String, dynamic> homeDataMap(dynamic response) {
  if (response is! Map) return const {};
  final map = response.map((key, value) => MapEntry(key.toString(), value));
  final data = map['data'];
  if (data is Map) {
    return data.map((key, value) => MapEntry(key.toString(), value));
  }
  return map;
}

Map<String, dynamic> _map(dynamic value) => value is Map
    ? value.map((key, value) => MapEntry(key.toString(), value))
    : const {};

List<String> _strings(dynamic value) =>
    value is List ? value.map((item) => item.toString()).toList() : const [];
