import '../../home/model/booking_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../profile/provider/profile_provider.dart';
import '../model/address_listmodel.dart';
import '../provider/address_provider.dart';

/// The "Saved Address" section of the pickup and drop detail screens: one
/// Home / Office / Other card per saved address (label icon, name • phone and
/// the address in a grey panel). Tapping a card calls [onSelect].
class SavedAddressList extends StatefulWidget {
  const SavedAddressList({super.key, required this.onSelect, this.selectedId});

  final ValueChanged<AddressModel> onSelect;
  final String? selectedId;

  /// The address as one line, falling back to its parts for older entries.
  static String addressText(AddressModel address) =>
      address.fullAddress.trim().isNotEmpty
      ? RoutePlace.joinParts([address.fullAddress])
      : RoutePlace.joinParts([
          address.line1,
          address.line2,
          address.city,
          address.state,
          address.postalCode,
        ]);

  @override
  State<SavedAddressList> createState() => _SavedAddressListState();
}

class _SavedAddressListState extends State<SavedAddressList> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = _read<AddressProvider>();
      if (provider != null && !provider.isLoading) provider.fetchAddresses();
      _read<ProfileProvider>()?.fetchProfile();
    });
  }

  T? _read<T>() {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AddressProvider?>();
    final profile = context.watch<ProfileProvider?>();
    final profileReady = profile != null && profile.hasLoaded;
    if (provider == null) return const SizedBox.shrink();
    final addresses = provider.distinctAddresses;
    // No saved addresses: hide the whole section (heading too) instead of
    // saying there are none.
    if (!provider.isLoading && addresses.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'saved_address_heading'.tr(),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: Fonts.sizeBold,
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (provider.isLoading && addresses.isEmpty)
          const Center(child: CircularProgressIndicator(strokeWidth: 2))
        else
          for (final address in addresses)
            _SavedAddressCard(
              key: ValueKey('saved-address-${address.id}'),
              address: address,
              name: address.name.trim().isNotEmpty
                  ? address.name.trim()
                  : (profileReady ? profile.fullName : ''),
              phone: address.phone.trim().isNotEmpty
                  ? address.phone.trim()
                  : (profileReady ? profile.localMobileNumber : ''),
              selected: widget.selectedId == address.id,
              onTap: () => widget.onSelect(address),
            ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _SavedAddressCard extends StatelessWidget {
  const _SavedAddressCard({
    super.key,
    required this.address,
    required this.name,
    required this.phone,
    required this.selected,
    required this.onTap,
  });

  final AddressModel address;
  final String name;
  final String phone;
  final bool selected;
  final VoidCallback onTap;

  String get _title {
    final label = address.label.trim().toLowerCase();
    if (label.isEmpty || label == 'home' || label == 'office') {
      return 'type_${address.type.name}'.tr();
    }
    return label == 'other' ? 'type_other'.tr() : address.label.trim();
  }

  @override
  Widget build(BuildContext context) {
    final contact = [
      name,
      phone.isEmpty ? '' : phone.localizeDigits(context),
    ].where((value) => value.trim().isNotEmpty).join('  •  ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? colorPrimary : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      padding: const EdgeInsets.all(11),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF0F2FF),
                        shape: BoxShape.circle,
                      ),
                      child: Image.asset(
                        CommonImages.addressIcon(address.type.name),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _title,
                            style: const TextStyle(
                              color: Color(0xFF1F1F1F),
                              fontSize: Fonts.sizeBold,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (contact.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              contact,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF626262),
                                fontSize: Fonts.sizeRegular,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (selected)
                      Icon(Icons.check_circle, color: colorPrimary, size: 22),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F7F8),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'address_label'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF626262),
                          fontSize: Fonts.sizeRegular,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        SavedAddressList.addressText(address),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF202020),
                          fontSize: Fonts.sizeRegular,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
