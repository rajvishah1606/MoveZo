import 'package:easy_localization/easy_localization.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/input_validators.dart';
import '../../../routes/app_navigator.dart';
import '../../pickup_location/screens/FullScreenMapPicker.dart';
import '../../profile/provider/profile_provider.dart';
import '../model/address_listmodel.dart';
import '../provider/address_provider.dart';
import 'address_input_field.dart';
import '../../../core/utlis/indian_mobile_formatter.dart';

/// Opens the full-screen map and returns the pinned place.
typedef AddressPinPicker =
    Future<PickedLocation?> Function(BuildContext context, LatLng start);

Future<PickedLocation?> _pickOnMap(BuildContext context, LatLng start) =>
    AppNavigator.pushRoute<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenMapPicker(
          initialLatLng: start,
          title: 'address_pin_title'.tr(),
        ),
      ),
    );

class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({
    super.key,
    this.existingAddress,
    this.pickPin = _pickOnMap,
  });
  final AddressModel? existingAddress;

  /// Overridable in tests.
  final AddressPinPicker pickPin;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _line1;
  late final TextEditingController _society;
  late final TextEditingController _landmark;
  late final TextEditingController _fullAddress;
  late final TextEditingController _city;
  late final TextEditingController _state;
  late final TextEditingController _postalCode;
  late final TextEditingController _country;
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _useMyNumber = false;

  /// Null until chosen on a new address.
  AddressType? _type;
  double? _latitude;
  double? _longitude;

  /// Pincode of the pinned place, when the map knows it.
  String _pinPincode = '';

  /// Set by Submit, to show what is missing under the pin and label.
  bool _submitted = false;
  late bool _isDefault;
  late final String _initialSignature;

  bool get isEditMode => widget.existingAddress != null;

  @override
  void initState() {
    super.initState();
    final address = widget.existingAddress;
    _line1 = TextEditingController(
      text: _addressFieldValue(address, [
        address?.houseApartmentShop,
        address?.line1,
      ]),
    );
    _society = TextEditingController(text: address?.societyName ?? '');
    _landmark = TextEditingController(text: address?.landmark ?? '');
    _fullAddress = TextEditingController(text: address?.fullAddress ?? '');
    _city = TextEditingController(text: address?.city ?? '');
    _state = TextEditingController(text: address?.state ?? '');
    _postalCode = TextEditingController(text: address?.postalCode ?? '');
    _country = TextEditingController(text: address?.country ?? 'India');
    _name = TextEditingController(text: address?.name ?? '');
    _phone = TextEditingController(text: address?.phone ?? '');
    _phone.addListener(_syncUseMyNumber);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeProfile()?.fetchProfile();
    });
    _type = address?.type;
    _latitude = address?.latitude;
    _longitude = address?.longitude;
    _isDefault = address?.isDefault ?? false;
    _initialSignature = _formSignature;
    for (final controller in _controllers) {
      controller.addListener(_onFormChanged);
    }
  }

  List<TextEditingController> get _controllers => [
    _line1,
    _society,
    _landmark,
    _fullAddress,
    _city,
    _state,
    _postalCode,
    _country,
    _name,
    _phone,
  ];

  String get _formSignature => [
    ..._controllers.map((controller) => controller.text.trim()),
    _type?.name ?? '',
    '$_latitude,$_longitude',
    _isDefault.toString(),
  ].join('\u0001');

  bool get _hasChanges => _formSignature != _initialSignature;

  void _onFormChanged() {
    if (mounted) setState(() {});
  }

  ProfileProvider? _maybeProfile() {
    try {
      return context.read<ProfileProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  /// Unticks the checkbox once the mobile is edited to another number.
  void _syncUseMyNumber() {
    if (!_useMyNumber) return;
    if (_phone.text.trim() != _maybeProfile()?.localMobileNumber) {
      setState(() => _useMyNumber = false);
    }
  }

  void _toggleUseMyNumber(bool use, String myNumber) {
    setState(() => _useMyNumber = use);
    final myName = _maybeProfile()?.fullName.trim() ?? '';
    if (use) {
      _phone.text = myNumber;
      if (myName.isNotEmpty) _name.text = myName;
    } else {
      if (_phone.text.trim() == myNumber) _phone.clear();
      if (myName.isNotEmpty && _name.text.trim() == myName) _name.clear();
    }
  }

  /// "Use My Mobile Number : 9876543210" fills Name and Mobile with the
  /// logged-in customer's details. Hidden until the profile has loaded.
  Widget _buildUseMyNumberRow(BuildContext context) {
    ProfileProvider? profile;
    try {
      profile = context.watch<ProfileProvider>();
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    final myNumber = profile.localMobileNumber;
    if (!profile.hasLoaded || myNumber.length != 10) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        key: const ValueKey('address-use-my-number'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => _toggleUseMyNumber(!_useMyNumber, myNumber),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              height: 32,
              child: Checkbox(
                value: _useMyNumber,
                onChanged: (value) =>
                    _toggleUseMyNumber(value ?? false, myNumber),
                activeColor: colorPrimary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                '${'use_my_mobile_number'.tr()} : $myNumber',
                style: const TextStyle(
                  fontSize: 13,
                  fontFamily: Fonts.satoshiMedium,
                  color: Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _addressFieldValue(AddressModel? address, List<String?> candidates) {
    final reservedValues = {
      address?.label.trim().toLowerCase(),
      address?.type.name.toLowerCase(),
      ...AddressType.values.map((type) => type.name.toLowerCase()),
    }..removeWhere((value) => value == null || value.isEmpty);
    for (final candidate in candidates) {
      final value = candidate?.trim() ?? '';
      if (value.isNotEmpty && !reservedValues.contains(value.toLowerCase())) {
        return value;
      }
    }
    return '';
  }

  Widget _error(String message) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        message,
        style: TextStyle(
          color: Colors.red.shade700,
          fontSize: Fonts.sizeRegular,
        ),
      ),
    ),
  );

  /// The map pin; typed text alone is not an address.
  Widget _buildPin() => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      children: [
        OutlinedButton.icon(
          key: const ValueKey('address-pin'),
          onPressed: _choosePin,
          icon: Icon(_hasPin ? Icons.check_circle : Icons.location_on_outlined),
          label: Text(
            (_hasPin ? 'address_pin_change' : 'address_pin_button').tr(),
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            foregroundColor: colorPrimary,
          ),
        ),
        if (_submitted && !_hasPin) _error('v_address_pin'.tr()),
      ],
    ),
  );

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  bool get _hasPin => _latitude != null && _longitude != null;

  Future<void> _choosePin() async {
    FocusScope.of(context).unfocus();
    final picked = await widget.pickPin(
      context,
      // Ahmedabad until there is a pin to start from.
      LatLng(_latitude ?? 23.0225, _longitude ?? 72.5714),
    );
    if (picked == null || !mounted) return;
    void fill(TextEditingController controller, String value) {
      if (value.trim().isNotEmpty) controller.text = value.trim();
    }

    _latitude = picked.latitude;
    _longitude = picked.longitude;
    _pinPincode = picked.pincode.trim();
    if (_fullAddress.text.trim().isEmpty) {
      fill(_fullAddress, picked.address);
    }
    fill(_city, picked.city);
    fill(_state, picked.state);
    fill(_postalCode, picked.pincode);
    setState(() {});
  }

  Future<void> _save() async {
    if (!_hasChanges) return;
    setState(() => _submitted = true);
    final valid = _formKey.currentState!.validate();
    final type = _type;
    if (!valid || !_hasPin || type == null) return;
    final provider = context.read<AddressProvider>();
    final address = AddressModel(
      id: widget.existingAddress?.id ?? '',
      type: type,
      label: type.name,
      houseApartmentShop: _line1.text,
      society: _society.text,
      line1: _line1.text,
      line2: _landmark.text,
      city: _city.text,
      state: _state.text,
      postalCode: _postalCode.text,
      country: _country.text,
      fullAddress: _fullAddress.text,
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      latitude: _latitude,
      longitude: _longitude,
      isDefault: _isDefault,
    );
    if (provider.isAlreadySaved(address)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('v_address_duplicate'.tr()),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    final success = isEditMode
        ? await provider.updateAddress(address)
        : await provider.addAddress(address);
    if (!mounted) return;
    if (success) {
      AppNavigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'address_save_failed'.tr()),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final saving = context.watch<AddressProvider>().isSaving;
    final canSubmit = _hasChanges && !saving;
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: isEditMode ? 'edit_address_title' : 'add_address_title',
        subtitle: 'profile_subtitle',
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: MovezoLayout.pageHorizontalPadding,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          children: [
                            _buildPin(),
                            AddressInputField(
                              label: 'house_shop_optional'.tr(),
                              controller: _line1,
                              validator: (value) => InputValidators.unitNumber(
                                value,
                                'v_house'.tr(),
                              ),
                            ),
                            AddressInputField(
                              label: 'society'.tr(),
                              controller: _society,
                              validator: (value) => InputValidators.length(
                                value,
                                'v_society'.tr(),
                                min: 2,
                                max: 60,
                              ),
                            ),
                            AddressInputField(
                              label: 'address_label'.tr(),
                              controller: _fullAddress,
                              validator: (value) => InputValidators.length(
                                value,
                                'v_address'.tr(),
                                min: 5,
                                max: 150,
                              ),
                            ),
                            AddressInputField(
                              key: const ValueKey('address-landmark'),
                              label: 'landmark_optional'.tr(),
                              controller: _landmark,
                              validator: (value) => InputValidators.length(
                                value,
                                'v_landmark'.tr(),
                                max: 60,
                                optional: true,
                              ),
                            ),
                            AddressInputField(
                              label: 'lbl_city'.tr(),
                              controller: _city,
                              validator: (value) => InputValidators.cityOrState(
                                value,
                                'field_required'.tr(),
                                'invalid_city'.tr(),
                              ),
                            ),
                            AddressInputField(
                              label: 'lbl_state'.tr(),
                              controller: _state,
                              validator: (value) => InputValidators.cityOrState(
                                value,
                                'field_required'.tr(),
                                'invalid_state'.tr(),
                              ),
                            ),
                            AddressInputField(
                              label: 'lbl_pincode'.tr(),
                              controller: _postalCode,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(6),
                              ],
                              validator: (value) {
                                final error = InputValidators.indianPincode(
                                  value,
                                  'field_required'.tr(),
                                  'invalid_pincode'.tr(),
                                );
                                if (error != null) return error;
                                return _pinPincode.isNotEmpty &&
                                        value!.trim() != _pinPincode
                                    ? 'v_pincode_pin'.tr()
                                    : null;
                              },
                            ),
                            AddressInputField(
                              label: 'address_contact_name'.tr(),
                              controller: _name,
                              validator: (value) => InputValidators.personName(
                                value,
                                'v_contact_name'.tr(),
                                max: 50,
                              ),
                            ),
                            AddressInputField(
                              label: 'address_mobile_label'.tr(),
                              controller: _phone,
                              keyboardType: TextInputType.number,
                              inputFormatters: IndianMobileTextFormatter.field,
                              validator: (value) =>
                                  InputValidators.mobileNumber(
                                    value,
                                    requiredMessage: 'sender_mobile_required'
                                        .tr(),
                                    invalidMessage: 'receiver_phone_error'.tr(),
                                  ),
                            ),
                            _buildUseMyNumberRow(context),
                            const SizedBox(height: 2),
                            Row(
                              children: AddressType.values
                                  .map(
                                    (type) => Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          right: type == AddressType.other
                                              ? 0
                                              : 8,
                                        ),
                                        child: _AddressTypeButton(
                                          label: 'type_${type.name}'.tr(),
                                          icon: CommonImages.addressIcon(
                                            type.name,
                                          ),
                                          selected: _type == type,
                                          onTap: () =>
                                              setState(() => _type = type),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            if (_submitted && _type == null)
                              _error('v_address_label'.tr()),
                            const SizedBox(height: 6),
                            Material(
                              type: MaterialType.transparency,
                              child: SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'set_as_default_address'.tr(),
                                  style: TextStyle(
                                    color: colorregulartext,
                                    fontSize: Fonts.sizeRegular,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                value: _isDefault,
                                activeThumbColor: colorPrimary,
                                onChanged: (value) =>
                                    setState(() => _isDefault = value),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: MovezoLayout.pageHorizontalPadding,
                  vertical: 20,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 45,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: _hasChanges ? primaryGradient : null,
                      color: _hasChanges ? null : const Color(0xFFDCE3ED),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ElevatedButton(
                      onPressed: canSubmit ? _save : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        disabledBackgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                      ),
                      child: saving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'submit'.tr(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.arrow_forward,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddressTypeButton extends StatelessWidget {
  const _AddressTypeButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? const Color(0xFFF0F2FF) : Colors.white,
    shape: RoundedRectangleBorder(
      side: BorderSide(
        color: selected ? colorPrimary : const Color(0xFFE1E1E1),
      ),
      borderRadius: BorderRadius.circular(10),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 44,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(icon, width: 19, height: 19),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? colorPrimary : colorregulartext,
                    fontSize: Fonts.sizeRegular,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
