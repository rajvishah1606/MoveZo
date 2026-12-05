import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
// ignore_for_file: file_names

import 'package:movezo/core/widgets/movezo_text_field.dart';
import '../../../core/constants/common_font.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/utlis/input_validators.dart';
import 'package:geocoding/geocoding.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movezo/features/fare%20estimation/screens/fare_estimation_screen.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../services/screens/place_search_screen.dart';
import '../../pickup_location/screens/FullScreenMapPicker.dart';

import '../../address/model/address_listmodel.dart';
import '../../address/model/recent_address_model.dart';
import '../../address/provider/recent_address_provider.dart';
import '../../address/provider/address_provider.dart';
import '../../address/widgets/save_address_selector.dart';
import '../../address/widgets/saved_address_list.dart';
import '../../home/provider/home_provider.dart';

/// Drop-off counterpart to PickUpLoactionSave.
class DropLoactionSave extends StatefulWidget {
  const DropLoactionSave({super.key});

  @override
  State<DropLoactionSave> createState() => _DropLoactionSaveState();
}

class _DropLoactionSaveState extends State<DropLoactionSave> {
  final TextEditingController dropController = TextEditingController();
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

  final _formKey = GlobalKey<FormState>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // See the matching comment in PickUpLoactionSave: ModalRoute.of
    // re-notifies when this route regains "current" status after the
    // picker pops back, so this must only run once or it'll overwrite
    // the newly-picked address with the original nav argument.
    if (_initializedFromArgs) return;

    selectedLocation =
        ModalRoute.of(context)!.settings.arguments as SelectedLocation;

    dropController.text = selectedLocation.address;

    _selectedLatLng = LatLng(
      selectedLocation.latitude,
      selectedLocation.longitude,
    );

    _initializedFromArgs = true;
  }

  @override
  void dispose() {
    _previewMap?.dispose();
    dropController.dispose();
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
          title: 'drop_location_title'.tr(),
          pinColor: Colors.green,
          confirmButtonLabel: 'confirm_drop_location'.tr(),
        ),
      ),
    );

    if (result == null) return;

    setState(() {
      _selectedSavedAddressId = null;
      dropController.text = result.address;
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
      dropController.text = text;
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

    // Same composition pattern as PickUpLoactionSave - full address, not
    // just the raw map-resolved one.
    final String fullDropAddress = [
      houseController.text.trim(),
      apartmentController.text.trim(),
      dropController.text.trim(),
      landmarkController.text.trim().isEmpty
          ? null
          : "Near ${landmarkController.text.trim()}",
    ].where((part) => part != null && part.isNotEmpty).join(", ");

    if (!await _saveAddressIfRequested()) return;
    if (!mounted) return;
    await _recordRecentDrop();
    if (!mounted) return;

    final double dropLat = latitude ?? selectedLocation.latitude;
    final double dropLng = longitude ?? selectedLocation.longitude;

    final homeProvider = context.read<HomeProvider>();
    homeProvider.setDropLocation(
      address: fullDropAddress,
      latitude: dropLat,
      longitude: dropLng,
      pin: selectedLocation.pincode,
      city: selectedLocation.city,
    );

    final pickupLat = homeProvider.pickupLatitude;
    final pickupLng = homeProvider.pickupLongitude;
    if (pickupLat != null &&
        pickupLng != null &&
        InputValidators.isDropTooClose(
          pickupLat,
          pickupLng,
          dropLat,
          dropLng,
        )) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('v_drop_too_close'.tr())));
      return;
    }
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => FareEstimationScreen(
          pickupAddress: homeProvider.pickupLocationController.text,
          pickupLatLng: pickupLat != null && pickupLng != null
              ? LatLng(pickupLat, pickupLng)
              : null,
          pickupPin: homeProvider.pickupPin,
          dropAddress: fullDropAddress,
          dropLatLng: LatLng(dropLat, dropLng),
          dropPin: selectedLocation.pincode,
        ),
      ),
    );
  }

  /// Records this drop in the recent addresses once, with the house, society,
  /// landmark and the Save-as label (Home / Office / custom) when chosen, so
  /// the list never holds an unlabelled copy of an address saved as Home.
  Future<void> _recordRecentDrop() async {
    final type = _saveAs;
    await context.read<RecentAddressProvider>().record(
      RecentAddressModel(
        id: '',
        type: RecentAddressType.drop,
        address: dropController.text.trim(),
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
        name: selectedLocation.name,
        phone: selectedLocation.phone,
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
        fullAddress: dropController.text,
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
        content: Text(provider.errorMessage ?? 'address_save_failed'.tr()),
      ),
    );
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: "drop_location_title",
        subtitle: "drop_location_subtitle",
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
                  controller: dropController,
                  label: 'drop_location_title'.tr(),
                  hintText: 'select_drop_location'.tr(),
                  icon: Icons.location_on_outlined,
                  readOnly: true,
                  onTap: _openMapPicker,
                  suffixIcon: TextButton(
                    onPressed: _openMapPicker,
                    child: Text('change'.tr()),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return "Please select a drop location";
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
                SaveAddressSelector(
                  selectedType: _saveAs,
                  otherLabelController: otherLabelController,
                  onChanged: (type) => setState(() => _saveAs = type),
                ),
                // buildInputField(
                //   controller: senderNameController,
                //   label: "Receiver Name",
                //   hintText: "Rajvi Shah",
                //   validator: (value) {
                //     if (value == null || value.trim().isEmpty) {
                //       return "Please enter receiver's name";
                //     }
                //     return null;
                //   },
                // ),
                // buildInputField(
                //   controller: senderNumberController,
                //   label: "Receiver Mobile Number",
                //   hintText: "9876543210",
                //   keyboardType: TextInputType.number,
                //   inputFormatters: [
                //     FilteringTextInputFormatter.digitsOnly,
                //     LengthLimitingTextInputFormatter(10),
                //   ],
                //   validator: (value) {
                //     if (value == null || value.trim().isEmpty) {
                //       return "Please enter a mobile number";
                //     }
                //     if (value.trim().length != 10) {
                //       return "Enter a valid 10-digit mobile number";
                //     }
                //     return null;
                //   },
                // ),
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
