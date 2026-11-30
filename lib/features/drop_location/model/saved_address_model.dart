class SavedAddressModel {
  final String id;
  final String titleKey; // e.g., 'address_home', 'address_office'
  final String name;
  final String phone;
  final String address;
  final String icon; // asset path, see CommonImages.addressIcon

  SavedAddressModel({
    required this.id,
    required this.titleKey,
    required this.name,
    required this.phone,
    required this.address,
    required this.icon,
  });
}
