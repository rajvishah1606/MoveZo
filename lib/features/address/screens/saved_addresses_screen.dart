import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../routes/app_navigator.dart';
import '../../profile/provider/profile_provider.dart';
import '../model/address_listmodel.dart';
import '../provider/address_provider.dart';
import '../widgets/address_form_screen.dart';

class SavedAddressesScreen extends StatefulWidget {
  const SavedAddressesScreen({super.key});

  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    _maybeProfile()?.fetchProfile();
    final provider = context.read<AddressProvider>();
    if (!await provider.fetchAddresses() && mounted) {
      _showMessage(
        provider.errorMessage ?? 'address_load_failed'.tr(),
        error: true,
      );
    }
  }

  ProfileProvider? _maybeProfile() {
    try {
      return context.read<ProfileProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Colors.red.shade700 : null,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _openForm([AddressModel? address]) async {
    final saved = await AppNavigator.pushRoute<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddressFormScreen(existingAddress: address),
      ),
    );
    if (saved == true && mounted) {
      _showMessage(
        (address == null ? 'address_added_success' : 'address_updated_success')
            .tr(),
      );
    }
  }

  Future<void> _delete(AddressModel address) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('delete_address'.tr()),
        content: Text('delete_address_confirmation'.tr()),
        actions: [
          TextButton(
            onPressed: () => AppNavigator.pop(dialogContext, false),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () => AppNavigator.pop(dialogContext, true),
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final provider = context.read<AddressProvider>();
    final deleted = await provider.deleteAddressAndCopies(address);
    if (!mounted) return;
    _showMessage(
      deleted
          ? 'address_deleted_success'.tr()
          : provider.errorMessage ?? 'address_delete_failed'.tr(),
      error: !deleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AddressProvider>();
    // Saved addresses have no contact of their own, so each card shows the
    // logged-in customer's name and mobile once the profile has loaded.
    final profile = context.watch<ProfileProvider?>();
    final profileReady = profile != null && profile.hasLoaded;
    // Each address once, also when copies were saved earlier.
    final addresses = state.distinctAddresses;
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: 'saved_addresses',
        subtitle: 'manage_address_subtitle',
        actionIcon: CommonImages.addImage,
        onActionTap: () => _openForm(),
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _load,
            child: addresses.isEmpty && !state.isLoading
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(height: MediaQuery.sizeOf(context).height * .25),
                      Icon(
                        Icons.location_off_outlined,
                        size: 52,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 12),
                      Center(child: Text('no_saved_addresses'.tr())),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: MovezoLayout.pageHorizontalPadding,
                      vertical: 12,
                    ),
                    itemCount: addresses.length,
                    itemBuilder: (_, index) => _AddressCard(
                      address: addresses[index],
                      fallbackName: profileReady ? profile.fullName : '',
                      fallbackPhone: profileReady
                          ? profile.localMobileNumber
                          : '',
                      icon: CommonImages.addressIcon(
                        addresses[index].type.name,
                      ),
                      deleting: state.deletingId == addresses[index].id,
                      onEdit: () => _openForm(addresses[index]),
                      onDelete: () => _delete(addresses[index]),
                    ),
                  ),
          ),
          if (state.isLoading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 2),
            ),
        ],
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({
    required this.address,
    required this.fallbackName,
    required this.fallbackPhone,
    required this.icon,
    required this.deleting,
    required this.onEdit,
    required this.onDelete,
  });

  final AddressModel address;
  final String fallbackName;
  final String fallbackPhone;
  final String icon;
  final bool deleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String get _name =>
      address.name.trim().isNotEmpty ? address.name.trim() : fallbackName;

  String get _phone =>
      address.phone.trim().isNotEmpty ? address.phone.trim() : fallbackPhone;

  String get _addressText {
    if (address.fullAddress.trim().isNotEmpty) {
      return address.fullAddress.trim();
    }
    return [
      address.line1,
      address.line2,
      address.city,
      address.state,
      address.postalCode,
      address.country,
    ].where((part) => part.trim().isNotEmpty).join(', ');
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              padding: EdgeInsets.all(9),
              decoration: const BoxDecoration(
                color: Color(0xFFF0F2FF),
                shape: BoxShape.circle,
              ),
              child: Image.asset(
                icon,
                width: 22,
                height: 22,
                fit: BoxFit.contain,
                color: colorPrimary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'type_${address.type.name}'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: Fonts.helveticaBold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      if (address.isDefault) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE7F8EC),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'default_address'.tr(),
                            style: const TextStyle(
                              color: Color(0xFF00A73A),
                              fontSize: Fonts.sizeBold,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (_name.isNotEmpty || _phone.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        if (_name.isNotEmpty)
                          Text(
                            _name,
                            style: const TextStyle(
                              color: Color(0xFF606060),
                              fontSize: Fonts.sizeRegular,
                            ),
                          ),
                        if (_name.isNotEmpty && _phone.isNotEmpty)
                          const Text(
                            '•',
                            style: TextStyle(color: Color(0xFF606060)),
                          ),
                        if (_phone.isNotEmpty)
                          Text(
                            _phone.localizeDigits(context),
                            style: const TextStyle(
                              color: Color(0xFF606060),
                              fontSize: Fonts.sizeRegular,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            deleting
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : PopupMenuButton<_AddressAction>(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.more_vert, size: 20),
                    onSelected: (action) => switch (action) {
                      _AddressAction.edit => onEdit(),
                      _AddressAction.delete => onDelete(),
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: _AddressAction.edit,
                        child: Text('edit'.tr()),
                      ),
                      PopupMenuItem(
                        value: _AddressAction.delete,
                        child: Text('delete'.tr()),
                      ),
                    ],
                  ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F7F7),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'address_label'.tr(),
                style: const TextStyle(
                  color: Color(0xFF606060),
                  fontSize: Fonts.sizeRegular,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                _addressText.localizeDigits(context),
                style: const TextStyle(
                  fontFamily: Fonts.helveticaRegular,
                  fontSize: 16,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

enum _AddressAction { edit, delete }
