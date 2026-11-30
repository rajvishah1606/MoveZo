enum RecentAddressType { pickup, drop }

class RecentAddressModel {
  const RecentAddressModel({
    required this.id,
    required this.type,
    required this.address,
    required this.pincode,
    required this.city,
    required this.state,
    this.country = 'India',
    this.houseApartmentShop = '',
    this.society = '',
    this.landmark = '',
    this.latitude,
    this.longitude,
    this.placeId = '',
    this.label = '',
    this.name = '',
    this.phone = '',
  });

  final String id;
  final RecentAddressType type;
  final String houseApartmentShop;
  final String society;
  final String address;
  final String pincode;
  final String city;
  final String state;
  final String country;
  final String landmark;
  final double? latitude;
  final double? longitude;
  final String placeId;
  final String label;
  final String name;
  final String phone;

  factory RecentAddressModel.fromJson(Map<String, dynamic> json) =>
      RecentAddressModel(
        id: (json['id'] ?? json['_id'] ?? '').toString(),
        type: json['type']?.toString().toLowerCase() == 'drop'
            ? RecentAddressType.drop
            : RecentAddressType.pickup,
        houseApartmentShop: (json['houseApartmentShop'] ?? '').toString(),
        society: (json['society'] ?? '').toString(),
        address: (json['address'] ?? json['formattedAddress'] ?? '').toString(),
        pincode: (json['pincode'] ?? json['postalCode'] ?? '').toString(),
        city: (json['city'] ?? '').toString(),
        state: (json['state'] ?? '').toString(),
        country: (json['country'] ?? 'India').toString(),
        landmark: (json['landmark'] ?? '').toString(),
        latitude: _number(json['latitude'] ?? json['lat']),
        longitude: _number(json['longitude'] ?? json['lng']),
        placeId: (json['placeId'] ?? '').toString(),
        label: (json['label'] ?? '').toString(),
        name: (json['name'] ?? json['customerName'] ?? '').toString(),
        phone: (json['phone'] ?? json['customerPhone'] ?? '').toString(),
      );

  Map<String, dynamic> toApiJson() => {
    'type': type.name,
    if (houseApartmentShop.trim().isNotEmpty)
      'houseApartmentShop': houseApartmentShop.trim(),
    if (society.trim().isNotEmpty) 'society': society.trim(),
    'address': address.trim(),
    'pincode': pincode.trim(),
    'city': city.trim(),
    'state': state.trim(),
    'label': label.trim(),
    'country': country.trim().isEmpty ? 'India' : country.trim(),
    if (landmark.trim().isNotEmpty) 'landmark': landmark.trim(),
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
    if (placeId.trim().isNotEmpty) 'placeId': placeId.trim(),
    if (name.trim().isNotEmpty) 'name': name.trim(),
    if (phone.trim().isNotEmpty) 'phone': phone.trim(),
  };

  static double? _number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');
}
