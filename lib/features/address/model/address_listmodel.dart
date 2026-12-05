enum AddressType { home, office, other }

class AddressModel {
  const AddressModel({
    required this.id,
    required this.type,
    required this.line1,
    required this.line2,
    required this.city,
    required this.state,
    required this.postalCode,
    this.label = '',
    this.fullAddress = '',
    this.houseApartmentShop = '',
    this.society = '',
    this.name = '',
    this.phone = '',
    this.country = 'India',
    this.latitude,
    this.longitude,
    this.isDefault = false,
  });

  final String id;
  final AddressType type;
  final String line1;
  final String line2;
  final String city;
  final String state;
  final String postalCode;
  final String label;
  final String fullAddress;
  final String houseApartmentShop;
  final String society;
  final String name;
  final String phone;
  final String country;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  /// The landmark. The API has no field for it, so it is kept in [line2].
  /// Older records repeat the society there (or have only [line2] for the
  /// society), which is not a landmark.
  String get landmark {
    final value = line2.trim();
    final name = society.trim().toLowerCase();
    return name.isEmpty || value.toLowerCase() == name ? '' : value;
  }

  /// The apartment / society, read from [line2] on older records without one.
  String get societyName =>
      society.trim().isNotEmpty ? society.trim() : line2.trim();

  AddressModel copyWith({bool? isDefault}) => AddressModel(
    id: id,
    type: type,
    label: label,
    fullAddress: fullAddress,
    houseApartmentShop: houseApartmentShop,
    society: society,
    name: name,
    phone: phone,
    line1: line1,
    line2: line2,
    city: city,
    state: state,
    postalCode: postalCode,
    country: country,
    latitude: latitude,
    longitude: longitude,
    isDefault: isDefault ?? this.isDefault,
  );

  factory AddressModel.fromJson(Map<String, dynamic> json) => AddressModel(
    id: (json['id'] ?? json['_id'] ?? '').toString(),
    type: _typeFromLabel(json['label']?.toString()),
    label: (json['label'] ?? '').toString(),
    houseApartmentShop: (json['houseApartmentShop'] ?? '').toString(),
    society: (json['society'] ?? '').toString(),
    name: (json['name'] ?? json['customerName'] ?? json['receiverName'] ?? '')
        .toString(),
    phone:
        (json['phone'] ?? json['customerPhone'] ?? json['receiverPhone'] ?? '')
            .toString(),
    line1: (json['line1'] ?? json['houseApartmentShop'] ?? '').toString(),
    line2: (json['line2'] ?? '').toString(),
    city: (json['city'] ?? '').toString(),
    state: (json['state'] ?? '').toString(),
    postalCode: (json['pincode'] ?? json['postalCode'] ?? '').toString(),
    fullAddress: (json['address'] ?? '').toString(),
    country: (json['country'] ?? 'India').toString(),
    latitude: _number(json['latitude']),
    longitude: _number(json['longitude']),
    isDefault: json['isDefault'] == true,
  );

  Map<String, dynamic> toApiJson() => {
    'label': label.trim().isEmpty ? type.name : label.trim(),
    'houseApartmentShop': houseApartmentShop.trim().isEmpty
        ? line1.trim()
        : houseApartmentShop.trim(),
    'society': society.trim(),
    'address': fullAddress.trim().isEmpty
        ? [
            line1.trim(),
            line2.trim(),
            city.trim(),
            state.trim(),
            postalCode.trim(),
          ].where((part) => part.isNotEmpty).join(', ')
        : fullAddress.trim(),
    'pincode': postalCode.trim(),
    'line1': line1.trim(),
    'line2': line2.trim(),
    'city': city.trim(),
    'state': state.trim(),
    'postalCode': postalCode.trim(),
    'country': country.trim().isEmpty ? 'India' : country.trim(),
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
    if (name.trim().isNotEmpty) 'customerName': name.trim(),
    if (phone.trim().isNotEmpty) 'customerPhone': phone.trim(),
    'isDefault': isDefault,
  };

  static AddressType _typeFromLabel(String? value) {
    return AddressType.values.firstWhere(
      (type) => type.name == value?.toLowerCase(),
      orElse: () => AddressType.other,
    );
  }

  static double? _number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');
}
