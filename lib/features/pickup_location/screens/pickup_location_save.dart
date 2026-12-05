import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:movezo/core/widgets/movezo_text_field.dart';
import '../../../core/constants/common_font.dart';
import 'package:movezo/routes/app_navigator.dart';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import '../../../core/utlis/input_validators.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movezo/core/constants/app_strings.dart';
import 'package:movezo/features/pickup_location/screens/FullScreenMapPicker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../services/screens/place_search_screen.dart';
import '../../address/model/address_listmodel.dart';
import '../../address/model/recent_address_model.dart';
import '../../address/provider/recent_address_provider.dart';
import '../../address/provider/address_provider.dart';
import '../../address/widgets/save_address_selector.dart';
import '../../address/widgets/saved_address_list.dart';
import '../../home/provider/home_provider.dart';
import '../../profile/provider/profile_provider.dart';
import '../../../core/utlis/indian_mobile_formatter.dart';

// class PickUpLoactionSave extends StatefulWidget {
//   const PickUpLoactionSave({super.key});
//
//   @override
//   State<PickUpLoactionSave> createState() => _PickUpLoationSaveState();
// }
//
// class _PickUpLoationSaveState extends State<PickUpLoactionSave> {
//
//
//   final TextEditingController pickupController = TextEditingController();
//   final TextEditingController houseController = TextEditingController();
//   final apartmentController = TextEditingController();
//   final landmarkController = TextEditingController();
//   double? latitude;
//   double? longitude;
//   late SelectedLocation selectedLocation;
//   GoogleMapController? _mapController;
//   late LatLng _selectedLatLng;
//
//
//   @override
//   void didChangeDependencies() {
//     super.didChangeDependencies();
//
//     selectedLocation =
//     ModalRoute.of(context)!.settings.arguments as SelectedLocation;
//
//     pickupController.text = selectedLocation.address;
//
//     _selectedLatLng = LatLng(
//       selectedLocation.latitude,
//       selectedLocation.longitude,
//     );
//   }
//
//   @override
//   void dispose() {
//     pickupController.dispose();
//     houseController.dispose();
//     super.dispose();
//   }
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: colorbackground,
//       appBar:CommonAppBar(
//         title: AppStrings.pickupLocation.tr(),
//         subtitle: "select_your_pick_up_location".tr(),
//        // actionIcon: Icons.add,
//         onActionTap: () {
//           // AppNavigator.pushRoute(
//           //   context,
//           //   MaterialPageRoute(
//           //     builder: (context) => const AddressFormScreen(),
//           //   ),
//           // );
//         },
//       ),
//       body: Padding(
//         padding: const EdgeInsets.only(left: 16, right: 16, top: 5),
//         child: Column(
//           children: [
//             // _buildInputField(
//             //   context: context,
//             //   controller: pickupController,
//             //   label: "From Location",
//             //   hintText: "",
//             //   icon: Icons.location_on_outlined
//             //
//             // ),
//             buildInputField(
//               controller: pickupController,
//               label: "Pickup Location",
//               hintText: "Select Pickup Location",
//               icon: Icons.location_on_outlined,
//               readOnly: true,
//               onTap: () {
//                 // Open Place Search
//               },
//             ),
//             //const SizedBox(height: 5),
//             SizedBox(
//               height: 220,
//               width: double.infinity,
//               child: ClipRRect(
//                 borderRadius: BorderRadius.circular(16),
//                 child: Stack(
//                   alignment: Alignment.center,
//                   children: [
//                     GoogleMap(
//                       initialCameraPosition: CameraPosition(
//                         target: _selectedLatLng,
//                         zoom: 16,
//                       ),
//                       onMapCreated: (controller) {
//                         _mapController = controller;
//                       },
//
//                       myLocationEnabled: true,
//                       myLocationButtonEnabled: true,
//                       zoomControlsEnabled: false,
//                       compassEnabled: false,
//                       mapToolbarEnabled: false,
//
//                       // Update the selected LatLng while dragging
//                       onCameraMove: (CameraPosition position) {
//                         _selectedLatLng = position.target;
//                       },
//
//                       // Called when user stops moving the map
//                       onCameraIdle: () async {
//                         print(_selectedLatLng.latitude);
//                         print(_selectedLatLng.longitude);
//
//                         // TODO:
//                         // Call Reverse Geocoding API here and update pickupController.text
//                         //
//                         // Example:
//                         // final address = await getAddress(
//                         //    _selectedLatLng.latitude,
//                         //    _selectedLatLng.longitude,
//                         // );
//                         //
//                         // setState(() {
//                         //   pickupController.text = address;
//                         // });
//                       },
//                     ),
//
//                     // Fixed marker at the center
//                     IgnorePointer(
//                       child: Transform.translate(
//                         offset: const Offset(0, -20),
//                         child: const Icon(
//                           Icons.location_pin,
//                           color: Colors.red,
//                           size: 45,
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//             buildInputField(
//               controller: houseController,
//               label: "House No",
//               hintText: "House No / Flat No",
//             ),
//             //const SizedBox(height: 5),
//             buildInputField(
//               controller: apartmentController,
//               label: "Apartment",
//               hintText: "Apartment / Society",
//             ),
//
//             buildInputField(
//               controller: landmarkController,
//               label: "Landmark",
//               hintText: "Nearby Landmark",
//             ),
//
//             const SizedBox(height: 5),
//           ],
//         ),
//       ),
//       bottomNavigationBar: SafeArea(
//        top: false,
//        child: Container(
//     padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
//     decoration: BoxDecoration(
//     color: Colors.white,
//     boxShadow: [
//     BoxShadow(
//     color: Colors.black.withOpacity(0.08),
//     blurRadius: 10,
//     offset: const Offset(0, -3),
//     ),
//     ],
//     ),
//     child: SizedBox(
//     height: 56,
//     width: double.infinity,
//     child: ElevatedButton(
//     onPressed: () {
//     // Submit
//     },
//     style: ElevatedButton.styleFrom(
//     backgroundColor: colorPrimary,
//     elevation: 0,
//     shape: RoundedRectangleBorder(
//     borderRadius: BorderRadius.circular(18),
//     ),
//     ),
//     child: Row(
//     mainAxisAlignment: MainAxisAlignment.center,
//     children: const [
//     Text(
//     "Submit",
//     style: TextStyle(
//     fontSize: 18,
//     fontWeight: FontWeight.w700,
//     color: Colors.white,
//     ),
//     ),
//     SizedBox(width: 10),
//     Icon(
//     Icons.arrow_forward,
//     color: Colors.white,
//     ),
//     ],
//     ),
//     ),
//     ),
//     ),
//        )
//     );
//   }
//   Widget buildInputField({
//     required TextEditingController controller,
//     required String hintText,
//     String? label,
//     IconData? icon,
//     bool readOnly = false,
//     int maxLines = 1,
//     TextInputType keyboardType = TextInputType.text,
//     VoidCallback? onTap,
//     Widget? suffixIcon,
//   }) {
//     return Container(
//       margin: const EdgeInsets.only(bottom: 16),
//       padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
//       decoration: BoxDecoration(
//         color: colorWhite,
//         borderRadius: BorderRadius.circular(16),
//         border: Border.all(color: Colors.grey.shade200),
//       ),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           if (icon != null) ...[
//             Padding(
//               padding: const EdgeInsets.only(top: 10),
//               child: Icon(
//                 icon,
//                 color: colorPrimary,
//                 size: 22,
//               ),
//             ),
//             const SizedBox(width: 12),
//           ],
//
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 if (label != null && label.isNotEmpty)
//                   Padding(
//                     padding: const EdgeInsets.only(bottom: 4),
//                     child: Text(
//                       label,
//                       style: const TextStyle(
//                         fontSize: 13,
//                         fontWeight: FontWeight.w600,
//                         color: Colors.grey,
//                       ),
//                     ),
//                   ),
//
//                 MovezoTextField(
//                   controller: controller,
//                   readOnly: readOnly,
//                   maxLines: maxLines,
//                   keyboardType: keyboardType,
//                   onTap: onTap,
//                   decoration: InputDecoration(
//                     hintText: hintText,
//                     border: InputBorder.none,
//                     isDense: true,
//                     contentPadding: EdgeInsets.zero,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//
//           if (suffixIcon != null) suffixIcon,
//         ],
//       ),
//     );
//   }
// }

class PickUpLoactionSave extends StatefulWidget {
  const PickUpLoactionSave({super.key});

  @override
  State<PickUpLoactionSave> createState() => _PickUpLoationSaveState();
}

class _PickUpLoationSaveState extends State<PickUpLoactionSave> {
  final TextEditingController pickupController = TextEditingController();
  final TextEditingController houseController = TextEditingController();
  final TextEditingController senderNameController = TextEditingController();
  final TextEditingController senderNumberController = TextEditingController();
  final apartmentController = TextEditingController();
  final landmarkController = TextEditingController();
  final otherLabelController = TextEditingController();
  AddressType? _saveAs;
  String? _selectedSavedAddressId;
  double? latitude;
  double? longitude;
  late SelectedLocation selectedLocation;
  late LatLng _selectedLatLng;
  GoogleMapController? _previewMap;
  bool _initializedFromArgs = false;

  // House, apartment and landmark are optional; sender fields are required.
  final _formKey = GlobalKey<FormState>();

  /// Whether the sender name/mobile are the logged-in customer's own.
  bool _useMyNumber = false;

  @override
  void initState() {
    super.initState();
    senderNumberController.addListener(_syncUseMyNumber);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Loaded so the "Use My Mobile Number" checkbox can show the number.
      _maybeProfile()?.fetchProfile();
    });
  }

  ProfileProvider? _maybeProfile() {
    try {
      return context.read<ProfileProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  /// Unticks the checkbox once the user edits the mobile to another number.
  void _syncUseMyNumber() {
    if (!_useMyNumber) return;
    final mine = _maybeProfile()?.localMobileNumber;
    if (senderNumberController.text.trim() != mine) {
      setState(() => _useMyNumber = false);
    }
  }

  void _toggleUseMyNumber(bool use, String myNumber) {
    setState(() => _useMyNumber = use);
    final myName = _maybeProfile()?.fullName.trim() ?? '';
    if (use) {
      senderNumberController.text = myNumber;
      if (myName.isNotEmpty) senderNameController.text = myName;
    } else {
      if (senderNumberController.text.trim() == myNumber) {
        senderNumberController.clear();
      }
      if (myName.isNotEmpty && senderNameController.text.trim() == myName) {
        senderNameController.clear();
      }
    }
  }

  /// "Use My Mobile Number : 9876543210" — fills sender name and mobile with
  /// the logged-in customer's details. Hidden until the profile has loaded.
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
    return InkWell(
      key: const ValueKey('pickup-use-my-number'),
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
              activeColor: const Color(0xFF1648FF),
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
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_initializedFromArgs) return;

    selectedLocation =
        ModalRoute.of(context)!.settings.arguments as SelectedLocation;

    pickupController.text = selectedLocation.address;

    _selectedLatLng = LatLng(
      selectedLocation.latitude,
      selectedLocation.longitude,
    );

    _initializedFromArgs = true;
  }

  @override
  void dispose() {
    _previewMap?.dispose();
    pickupController.dispose();
    houseController.dispose();
    senderNameController.dispose();
    senderNumberController.dispose();
    apartmentController.dispose();
    landmarkController.dispose();
    otherLabelController.dispose();
    super.dispose();
  }

  Future<void> _openMapPicker() async {
    final PickedLocation? result = await AppNavigator.pushRoute<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenMapPicker(
          initialLatLng: _selectedLatLng,
          title: 'pickup_location'.tr(),
          pinColor: Colors.green,
          confirmButtonLabel: 'confirm_pickup_location'.tr(),
        ),
      ),
    );

    if (result == null) return;

    setState(() {
      _selectedSavedAddressId = null;
      pickupController.text = result.address;
      latitude = result.latitude;
      longitude = result.longitude;
      _selectedLatLng = LatLng(result.latitude, result.longitude);
      selectedLocation = SelectedLocation(
        address: result.address,
        latitude: result.latitude,
        longitude: result.longitude,
        pincode: result.pincode,
        city: result.city,
        state: result.state,
        country: result.country,
      );
    });
    // The preview map only reads its initial camera, so move it explicitly.
    await _previewMap?.moveCamera(
      CameraUpdate.newLatLngZoom(_selectedLatLng, 16),
    );
  }

  /// Uses a saved address as this location: fills the address, house,
  /// apartment and landmark fields, moves the map and selection, so Submit
  /// can continue straight away.
  Future<void> _selectSavedAddress(AddressModel address) async {
    final text = SavedAddressList.addressText(address);
    var lat = address.latitude;
    var lng = address.longitude;
    setState(() {
      _selectedSavedAddressId = address.id;
      _saveAs = null; // already saved, so don't save it again on Submit
      // A saved address carries no sender details: hide and clear them.
      _useMyNumber = false;
      senderNameController.clear();
      senderNumberController.clear();
      pickupController.text = text;
      houseController.text = address.houseApartmentShop.isNotEmpty
          ? address.houseApartmentShop
          : address.line1;
      apartmentController.text = address.societyName;
      landmarkController.text = address.landmark;
    });
    if (lat == null || lng == null) {
      // Older saved addresses may lack coordinates; resolve them best-effort.
      try {
        final matches = await locationFromAddress(text);
        if (matches.isNotEmpty) {
          lat = matches.first.latitude;
          lng = matches.first.longitude;
        }
      } catch (_) {}
    }
    if (!mounted || _selectedSavedAddressId != address.id) return;
    final point = LatLng(
      lat ?? _selectedLatLng.latitude,
      lng ?? _selectedLatLng.longitude,
    );
    setState(() {
      latitude = point.latitude;
      longitude = point.longitude;
      _selectedLatLng = point;
      selectedLocation = SelectedLocation(
        address: text,
        latitude: point.latitude,
        longitude: point.longitude,
        pincode: address.postalCode,
        city: address.city,
        state: address.state,
        country: address.country,
        name: address.name,
        phone: address.phone,
      );
    });
    await _previewMap?.moveCamera(CameraUpdate.newLatLngZoom(point, 16));
  }

  Future<void> _onSubmit() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    final String fullAddress = [
      houseController.text.trim(),
      apartmentController.text.trim(),
      pickupController.text.trim(),
      landmarkController.text.trim().isEmpty
          ? null
          : "Near ${landmarkController.text.trim()}",
    ].where((part) => part != null && part.isNotEmpty).join(", ");

    if (!await _saveAddressIfRequested()) return;
    if (!mounted) return;
    await _recordRecentPickup();
    if (!mounted) return;

    context.read<HomeProvider>().setPickupLocation(
      address: fullAddress,
      latitude: latitude ?? selectedLocation.latitude,
      longitude: longitude ?? selectedLocation.longitude,
      pin: selectedLocation.pincode,
      city: selectedLocation.city,
      contactName: senderNameController.text,
      contactPhone: senderNumberController.text,
    );

    AppNavigator.popToFirst(context);
  }

  /// Records this pickup in the recent addresses with the sender's name and
  /// mobile, plus the Save-as label (Home / Office / custom) when one was
  /// chosen. A failure never blocks the booking.
  Future<void> _recordRecentPickup() async {
    final type = _saveAs;
    await context.read<RecentAddressProvider>().record(
      RecentAddressModel(
        id: '',
        type: RecentAddressType.pickup,
        address: pickupController.text.trim(),
        pincode: selectedLocation.pincode,
        city: selectedLocation.city,
        state: selectedLocation.state,
        country: selectedLocation.country,
        houseApartmentShop: houseController.text,
        society: apartmentController.text,
        landmark: landmarkController.text,
        latitude: latitude ?? selectedLocation.latitude,
        longitude: longitude ?? selectedLocation.longitude,
        label: type == null
            ? ''
            : type == AddressType.other
            ? otherLabelController.text.trim()
            : type.name,
        name: senderNameController.text.trim(),
        phone: senderNumberController.text.trim(),
      ),
    );
  }

  Future<bool> _saveAddressIfRequested() async {
    final type = _saveAs;
    if (type == null) return true;
    final provider = context.read<AddressProvider>();
    final success = await provider.addAddress(
      AddressModel(
        id: '',
        type: type,
        label: type == AddressType.other
            ? otherLabelController.text.trim()
            : type.name,
        houseApartmentShop: houseController.text,
        society: apartmentController.text,
        fullAddress: pickupController.text,
        name: senderNameController.text.trim(),
        phone: senderNumberController.text.trim(),
        line1: [
          houseController.text.trim(),
          apartmentController.text.trim(),
        ].where((part) => part.isNotEmpty).join(', '),
        line2: landmarkController.text,
        city: selectedLocation.city,
        state: selectedLocation.state,
        postalCode: selectedLocation.pincode,
        country: selectedLocation.country,
        latitude: latitude ?? selectedLocation.latitude,
        longitude: longitude ?? selectedLocation.longitude,
      ),
    );
    if (!mounted || success) return success;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(provider.errorMessage ?? 'Unable to save address'),
      ),
    );
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: AppStrings.pickupLocation.tr(),
        subtitle: "select_your_pick_up_location".tr(),
        onActionTap: () {},
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.only(
              left: MovezoLayout.pageHorizontalPadding,
              right: MovezoLayout.pageHorizontalPadding,
              top: 5,
            ),
            child: Column(
              children: [
                buildInputField(
                  controller: pickupController,
                  label: 'pickup_location'.tr(),
                  hintText: 'select_pickup_location'.tr(),
                  icon: Icons.location_on_outlined,
                  readOnly: true,
                  onTap: _openMapPicker,
                  suffixIcon: TextButton(
                    onPressed: _openMapPicker,
                    child: Text('change'.tr()),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return "Please select a pickup location";
                    }
                    return null;
                  },
                ),
                SizedBox(
                  height: 220,
                  width: double.infinity,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        IgnorePointer(
                          child: GoogleMap(
                            initialCameraPosition: CameraPosition(
                              target: _selectedLatLng,
                              zoom: 16,
                            ),
                            myLocationEnabled: false,
                            zoomControlsEnabled: false,
                            compassEnabled: false,
                            mapToolbarEnabled: false,
                            onMapCreated: (controller) =>
                                _previewMap = controller,
                          ),
                        ),
                        const AppImageIcon(
                          CommonImages.map_icon,
                          color: Colors.green,
                          size: 45,
                        ),
                        Positioned.fill(
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(onTap: _openMapPicker),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: buildInputField(
                        controller: houseController,
                        label: "House No (optional)",
                        hintText: 'house_flat_optional'.tr(),
                        validator: (value) =>
                            InputValidators.unitNumber(value, 'v_house'.tr()),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      flex: 1,
                      child: buildInputField(
                        controller: apartmentController,
                        label: "Apartment (optional)",
                        hintText: 'apartment_society_optional'.tr(),
                        // A saved address needs a society; booking alone does not.
                        validator: (value) =>
                            _saveAs != null && (value ?? '').trim().isEmpty
                            ? 'v_society_to_save'.tr()
                            : InputValidators.length(
                                value,
                                'v_society'.tr(),
                                min: 2,
                                max: 60,
                                optional: true,
                              ),
                      ),
                    ),
                  ],
                ),
                buildInputField(
                  controller: landmarkController,
                  label: 'landmark_optional'.tr(),
                  hintText: 'landmark'.tr(),
                  validator: (value) => InputValidators.length(
                    value,
                    'v_landmark'.tr(),
                    max: 60,
                    optional: true,
                  ),
                ),
                if (_selectedSavedAddressId == null) ...[
                  buildInputField(
                    key: const ValueKey('pickup-sender-name'),
                    controller: senderNameController,
                    label: 'sender_name_label'.tr(),
                    // Neutral hint: never a real person's name or number.
                    hintText: 'sender_name_hint'.tr(),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'sender_name_error'.tr();
                      }
                      return InputValidators.personName(
                        value,
                        'v_contact_name'.tr(),
                        max: 50,
                      );
                    },
                  ),
                  buildInputField(
                    key: const ValueKey('pickup-sender-mobile'),
                    controller: senderNumberController,
                    label: 'sender_mobile_label'.tr(),
                    hintText: 'receiver_phone_hint'.tr(),
                    keyboardType: TextInputType.number,
                    inputFormatters: IndianMobileTextFormatter.field,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'sender_mobile_required'.tr();
                      }
                      if (!InputValidators.isValidIndianMobile(value)) {
                        return 'receiver_phone_error'.tr();
                      }
                      return null;
                    },
                  ),
                  _buildUseMyNumberRow(context),
                ],
                SaveAddressSelector(
                  selectedType: _saveAs,
                  otherLabelController: otherLabelController,
                  onChanged: (type) => setState(() => _saveAs = type),
                ),
                SavedAddressList(
                  selectedId: _selectedSavedAddressId,
                  onSelect: _selectSavedAddress,
                ),
                const SizedBox(height: 5),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          20,
          MovezoLayout.pageHorizontalPadding,
          20,
        ),
        decoration: movezoBottomSurfaceDecoration,
        child: SizedBox(
          height: 56,
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _onSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: colorPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'submit'.tr(),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: 10),
                Icon(Icons.arrow_forward, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget buildInputField({
    required TextEditingController controller,
    required String hintText,
    Key? key,
    String? label,
    IconData? icon,
    bool readOnly = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    VoidCallback? onTap,
    Widget? suffixIcon,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: colorWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Icon(icon, color: colorPrimary, size: 22),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label != null && label.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: Fonts.sizeBold,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                MovezoTextField(
                  controller: controller,
                  readOnly: readOnly,
                  maxLines: maxLines,
                  keyboardType: keyboardType,
                  inputFormatters: inputFormatters,
                  onTap: onTap,
                  validator: validator,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  decoration: InputDecoration(
                    hintText: hintText,
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    errorMaxLines: 2,
                  ),
                ),
              ],
            ),
          ),
          if (suffixIcon != null) suffixIcon,
        ],
      ),
    );
  }
}

//
// class PickUpLoactionSave extends StatefulWidget {
//   const PickUpLoactionSave({super.key});
//
//   @override
//   State<PickUpLoactionSave> createState() => _PickUpLoationSaveState();
// }
//
// class _PickUpLoationSaveState extends State<PickUpLoactionSave> {
//   final TextEditingController pickupController = TextEditingController();
//   final TextEditingController houseController = TextEditingController();
//   final apartmentController = TextEditingController();
//   final landmarkController = TextEditingController();
//   double? latitude;
//   double? longitude;
//   late SelectedLocation selectedLocation;
//   GoogleMapController? _mapController;
//   late LatLng _selectedLatLng;
//
//   // ---- Full-screen map picker state ----
//   // This is the whole feature: when true, the map takes over ~90% of the
//   // screen (Porter/Uber style) so the user can drag to reposition the pin.
//   // When false, you're back to your normal compact form.
//   bool _isPickingLocation = false;
//   bool _isResolvingAddress = false;
//   String _resolvedAddress = "";
//
//   @override
//   void didChangeDependencies() {
//     super.didChangeDependencies();
//
//     selectedLocation =
//     ModalRoute.of(context)!.settings.arguments as SelectedLocation;
//
//     pickupController.text = selectedLocation.address;
//     _resolvedAddress = selectedLocation.address;
//
//     _selectedLatLng = LatLng(
//       selectedLocation.latitude,
//       selectedLocation.longitude,
//     );
//   }
//
//   @override
//   void dispose() {
//     pickupController.dispose();
//     houseController.dispose();
//     apartmentController.dispose();
//     landmarkController.dispose();
//     super.dispose();
//   }
//
//   void _openMapPicker() {
//     setState(() {
//       _isPickingLocation = true;
//     });
//   }
//
//   void _confirmMapPickerSelection() {
//     setState(() {
//       pickupController.text = _resolvedAddress;
//       latitude = _selectedLatLng.latitude;
//       longitude = _selectedLatLng.longitude;
//       _isPickingLocation = false;
//     });
//   }
//
//   // Reverse geocoding - fills in the TODO from your original onCameraIdle.
//   // Runs every time the user stops dragging the map.
//   Future<void> _reverseGeocode(LatLng position) async {
//     setState(() {
//       _isResolvingAddress = true;
//     });
//
//     try {
//       final placemarks = await geocoding.placemarkFromCoordinates(
//         position.latitude,
//         position.longitude,
//       );
//
//       if (!mounted) return;
//
//       if (placemarks.isNotEmpty) {
//         final p = placemarks.first;
//         final parts = [
//           p.name,
//           p.street,
//           p.subLocality,
//           p.locality,
//         ].where((s) => s != null && s.trim().isNotEmpty).toSet().toList();
//
//         setState(() {
//           _resolvedAddress =
//           parts.isNotEmpty ? parts.join(', ') : 'Unknown location';
//           _isResolvingAddress = false;
//         });
//       } else {
//         setState(() {
//           _resolvedAddress =
//           '${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}';
//           _isResolvingAddress = false;
//         });
//       }
//     } catch (_) {
//       if (!mounted) return;
//       // Reverse geocoding can fail (no network, no API key configured,
//       // etc.) - fall back to raw coordinates instead of leaving the sheet
//       // stuck on the loading shimmer forever.
//       setState(() {
//         _resolvedAddress =
//         '${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}';
//         _isResolvingAddress = false;
//       });
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: colorbackground,
//       // No app bar at all while picking - the back button floats directly
//       // on top of the map instead, same as the reference video.
//       appBar: _isPickingLocation
//           ? null
//           : CommonAppBar(
//         title: AppStrings.pickupLocation.tr(),
//         subtitle: "select_your_pick_up_location".tr(),
//         onActionTap: () {},
//       ),
//       body: AnimatedSwitcher(
//         duration: const Duration(milliseconds: 300),
//         switchInCurve: Curves.easeOut,
//         switchOutCurve: Curves.easeIn,
//         child: _isPickingLocation
//             ? _buildFullScreenMapPicker()
//             : _buildCompactForm(),
//       ),
//       bottomNavigationBar: _isPickingLocation
//           ? null
//           : SafeArea(
//         top: false,
//         child: Container(
//           padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
//           decoration: BoxDecoration(
//             color: Colors.white,
//             boxShadow: [
//               BoxShadow(
//                 color: Colors.black.withOpacity(0.08),
//                 blurRadius: 10,
//                 offset: const Offset(0, -3),
//               ),
//             ],
//           ),
//           child: SizedBox(
//             height: 56,
//             width: double.infinity,
//             child: ElevatedButton(
//               onPressed: () {
//                 // Submit
//               },
//               style: ElevatedButton.styleFrom(
//                 backgroundColor: colorPrimary,
//                 elevation: 0,
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(18),
//                 ),
//               ),
//               child: Row(
//                 mainAxisAlignment: MainAxisAlignment.center,
//                 children: const [
//                   Text(
//                     "Submit",
//                     style: TextStyle(
//                       fontSize: 18,
//                       fontWeight: FontWeight.w700,
//                       color: Colors.white,
//                     ),
//                   ),
//                   SizedBox(width: 10),
//                   Icon(
//                     Icons.arrow_forward,
//                     color: Colors.white,
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }
//
//   /// ---------------- COMPACT FORM (default state) ----------------
//   Widget _buildCompactForm() {
//     return SingleChildScrollView(
//       key: const ValueKey('compact'),
//       padding: const EdgeInsets.only(left: 16, right: 16, top: 5),
//       child: Column(
//         children: [
//           buildInputField(
//             controller: pickupController,
//             label: "Pickup Location",
//             hintText: "Select Pickup Location",
//             icon: Icons.location_on_outlined,
//             readOnly: true,
//             onTap: _openMapPicker,
//             suffixIcon: TextButton(
//               onPressed: _openMapPicker,
//               child: const Text("Change"),
//             ),
//           ),
//           SizedBox(
//             height: 220,
//             width: double.infinity,
//             child: ClipRRect(
//               borderRadius: BorderRadius.circular(16),
//               child: Stack(
//                 alignment: Alignment.center,
//                 children: [
//                   IgnorePointer(
//                     // Preview only - dragging/interacting here just opens
//                     // the full picker instead, same as the reference app.
//                     child: GoogleMap(
//                       initialCameraPosition: CameraPosition(
//                         target: _selectedLatLng,
//                         zoom: 16,
//                       ),
//                       myLocationEnabled: false,
//                       zoomControlsEnabled: false,
//                       compassEnabled: false,
//                       mapToolbarEnabled: false,
//                     ),
//                   ),
//                   const Icon(
//                     Icons.location_pin,
//                     color: Colors.red,
//                     size: 45,
//                   ),
//                   Positioned.fill(
//                     child: Material(
//                       color: Colors.transparent,
//                       child: InkWell(onTap: _openMapPicker),
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//           buildInputField(
//             controller: houseController,
//             label: "House No",
//             hintText: "House No / Flat No",
//           ),
//           buildInputField(
//             controller: apartmentController,
//             label: "Apartment",
//             hintText: "Apartment / Society",
//           ),
//           buildInputField(
//             controller: landmarkController,
//             label: "Landmark",
//             hintText: "Nearby Landmark",
//           ),
//           const SizedBox(height: 5),
//         ],
//       ),
//     );
//   }
//
//   /// ---------------- FULL-SCREEN MAP PICKER (~90% of screen) ----------
//   Widget _buildFullScreenMapPicker() {
//     final double screenHeight = MediaQuery.of(context).size.height;
//
//     return SizedBox(
//       key: const ValueKey('picker'),
//       height: screenHeight,
//       child: Stack(
//         children: [
//           Positioned.fill(
//             child: GoogleMap(
//               initialCameraPosition: CameraPosition(
//                 target: _selectedLatLng,
//                 zoom: 16,
//               ),
//               onMapCreated: (controller) {
//                 _mapController = controller;
//               },
//               myLocationEnabled: true,
//               myLocationButtonEnabled: false,
//               zoomControlsEnabled: false,
//               compassEnabled: false,
//               mapToolbarEnabled: false,
//               onCameraMove: (CameraPosition position) {
//                 _selectedLatLng = position.target;
//               },
//               onCameraIdle: () {
//                 _reverseGeocode(_selectedLatLng);
//               },
//             ),
//           ),
//
//           // Fixed pin at the exact center of the map - the map moves
//           // underneath it as the user drags, which is what makes it feel
//           // like you're "picking" a point rather than moving a marker.
//           IgnorePointer(
//             child: Align(
//               alignment: Alignment.center,
//               child: Transform.translate(
//                 offset: const Offset(0, -20),
//                 child: const Icon(
//                   Icons.location_pin,
//                   color: Colors.green,
//                   size: 48,
//                 ),
//               ),
//             ),
//           ),
//
//           // Floating back button - replaces the app bar while picking.
//           Positioned(
//             top: MediaQuery.of(context).padding.top + 12,
//             left: 16,
//             child: _RoundIconButton(
//               icon: Icons.arrow_back,
//               onTap: () {
//                 setState(() {
//                   _isPickingLocation = false;
//                 });
//               },
//             ),
//           ),
//
//           // Recenter-on-my-location button.
//           Positioned(
//             bottom: 190,
//             right: 16,
//             child: _RoundIconButton(
//               icon: Icons.my_location,
//               onTap: () async {
//                 if (_mapController == null) return;
//                 await _mapController!.animateCamera(
//                   CameraUpdate.newLatLng(_selectedLatLng),
//                 );
//               },
//             ),
//           ),
//
//           // Bottom sheet: resolved address + confirm button.
//           Positioned(
//             left: 0,
//             right: 0,
//             bottom: 0,
//             child: Container(
//               padding: EdgeInsets.fromLTRB(
//                 16,
//                 16,
//                 16,
//                 MediaQuery.of(context).padding.bottom + 16,
//               ),
//               decoration: const BoxDecoration(
//                 color: Colors.white,
//                 borderRadius: BorderRadius.only(
//                   topLeft: Radius.circular(20),
//                   topRight: Radius.circular(20),
//                 ),
//                 boxShadow: [
//                   BoxShadow(
//                     color: Colors.black26,
//                     blurRadius: 16,
//                     offset: Offset(0, -4),
//                   ),
//                 ],
//               ),
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   _isResolvingAddress
//                       ? const _AddressShimmer()
//                       : Row(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       const Icon(
//                         Icons.location_on,
//                         color: Colors.green,
//                         size: 20,
//                       ),
//                       const SizedBox(width: 8),
//                       Expanded(
//                         child: Text(
//                           _resolvedAddress,
//                           maxLines: 2,
//                           overflow: TextOverflow.ellipsis,
//                           style: const TextStyle(
//                             fontSize: 15,
//                             fontWeight: FontWeight.w600,
//                           ),
//                         ),
//                       ),
//                     ],
//                   ),
//                   const SizedBox(height: 16),
//                   SizedBox(
//                     height: 52,
//                     width: double.infinity,
//                     child: ElevatedButton(
//                       onPressed: _isResolvingAddress
//                           ? null
//                           : _confirmMapPickerSelection,
//                       style: ElevatedButton.styleFrom(
//                         backgroundColor: colorPrimary,
//                         elevation: 0,
//                         shape: RoundedRectangleBorder(
//                           borderRadius: BorderRadius.circular(16),
//                         ),
//                       ),
//                       child: const Text(
//                         "Confirm Pickup Location",
//                         style: TextStyle(
//                           fontSize: 16,
//                           fontWeight: FontWeight.w700,
//                           color: Colors.white,
//                         ),
//                       ),
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   Widget buildInputField({
//     required TextEditingController controller,
//     required String hintText,
//     String? label,
//     IconData? icon,
//     bool readOnly = false,
//     int maxLines = 1,
//     TextInputType keyboardType = TextInputType.text,
//     VoidCallback? onTap,
//     Widget? suffixIcon,
//   }) {
//     return Container(
//       margin: const EdgeInsets.only(bottom: 16),
//       padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
//       decoration: BoxDecoration(
//         color: colorWhite,
//         borderRadius: BorderRadius.circular(16),
//         border: Border.all(color: Colors.grey.shade200),
//       ),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           if (icon != null) ...[
//             Padding(
//               padding: const EdgeInsets.only(top: 10),
//               child: Icon(
//                 icon,
//                 color: colorPrimary,
//                 size: 22,
//               ),
//             ),
//             const SizedBox(width: 12),
//           ],
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 if (label != null && label.isNotEmpty)
//                   Padding(
//                     padding: const EdgeInsets.only(bottom: 4),
//                     child: Text(
//                       label,
//                       style: const TextStyle(
//                         fontSize: 13,
//                         fontWeight: FontWeight.w600,
//                         color: Colors.grey,
//                       ),
//                     ),
//                   ),
//                 MovezoTextField(
//                   controller: controller,
//                   readOnly: readOnly,
//                   maxLines: maxLines,
//                   keyboardType: keyboardType,
//                   onTap: onTap,
//                   decoration: InputDecoration(
//                     hintText: hintText,
//                     border: InputBorder.none,
//                     isDense: true,
//                     contentPadding: EdgeInsets.zero,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           if (suffixIcon != null) suffixIcon,
//         ],
//       ),
//     );
//   }
// }
//
// class _RoundIconButton extends StatelessWidget {
//   final IconData icon;
//   final VoidCallback onTap;
//
//   const _RoundIconButton({required this.icon, required this.onTap});
//
//   @override
//   Widget build(BuildContext context) {
//     return Material(
//       color: Colors.white,
//       shape: const CircleBorder(),
//       elevation: 4,
//       child: InkWell(
//         customBorder: const CircleBorder(),
//         onTap: onTap,
//         child: Padding(
//           padding: const EdgeInsets.all(12),
//           child: Icon(icon, color: Colors.black87, size: 22),
//         ),
//       ),
//     );
//   }
// }
//
// /// Loading shimmer shown in the bottom sheet while the dragged pin's
// /// address is being reverse-geocoded - matches the grey placeholder bars
// /// visible in the reference recording right after you stop dragging.
// class _AddressShimmer extends StatelessWidget {
//   const _AddressShimmer();
//
//   @override
//   Widget build(BuildContext context) {
//     Widget bar(double width, double height) => Container(
//       width: width,
//       height: height,
//       decoration: BoxDecoration(
//         color: Colors.grey.shade300,
//         borderRadius: BorderRadius.circular(6),
//       ),
//     );
//
//     return Row(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         bar(20, 20),
//         const SizedBox(width: 8),
//         Expanded(
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               bar(double.infinity, 14),
//               const SizedBox(height: 6),
//               bar(160, 14),
//             ],
//           ),
//         ),
//       ],
//     );
//   }
// }
