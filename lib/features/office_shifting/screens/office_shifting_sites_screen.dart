import 'package:movezo/core/widgets/route_point_marker.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:movezo/features/address/model/recent_address_model.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';

import '../../../services/screens/place_search_screen.dart';
import '../../pickup_location/screens/FullScreenMapPicker.dart';
import '../../../core/utlis/input_validators.dart';
import '../provider/office_shifting_provider.dart';
import '../widgets/office_flow_widgets.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/widgets/movezo_dashed_line.dart';
import '../../../core/widgets/movezo_info_button.dart';
import 'office_site_details_screen.dart';
import 'office_shifting_survey_screen.dart';
import '../../../core/utlis/indian_mobile_formatter.dart';

class OfficeShiftingSitesScreen extends StatefulWidget {
  const OfficeShiftingSitesScreen({super.key});

  @override
  State<OfficeShiftingSitesScreen> createState() =>
      _OfficeShiftingSitesScreenState();
}

class _OfficeShiftingSitesScreenState extends State<OfficeShiftingSitesScreen> {
  bool _validationSubmitted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<OfficeShiftingProvider>().loadCurrentLocation();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OfficeShiftingProvider>();
    return OfficeFlowScaffold(
      title: 'office_sites'.tr(),
      subtitle: 'It helps us to understand the shipment',
      step: 2,
      buttonLabel: 'continue'.tr(),
      isLoading: provider.isLoading,
      errorMessage: provider.errorMessage,
      onContinue: () async {
        setState(() => _validationSubmitted = true);
        provider.clearError();
        if (InputValidators.required(
                  provider.fromController.text,
                  'Please select the pickup location',
                ) !=
                null ||
            InputValidators.required(
                  provider.toController.text,
                  'Please select the drop location',
                ) !=
                null ||
            InputValidators.mobileNumber(provider.sitePhoneController.text) !=
                null ||
            InputValidators.required(
                  provider.siteContactController.text,
                  'Please enter the site contact name',
                ) !=
                null ||
            _siteNameError(provider.siteContactController.text) != null) {
          return;
        }
        if (InputValidators.isSamePlace(
          provider.fromLatitude,
          provider.fromLongitude,
          provider.toLatitude,
          provider.toLongitude,
        )) {
          provider.setError('v_sites_same'.tr());
          return;
        }
        final moveStart = provider.moveStartDateTime;
        if (moveStart == null) {
          provider.setError('Please select a move date and preferred time.');
          return;
        }
        if (moveStart.isBefore(DateTime.now())) {
          provider.setError('office_move_time_past'.tr());
          return;
        }
        final today = DateUtils.dateOnly(DateTime.now());
        if (moveStart.isBefore(
          DateTime(today.year, today.month, today.day + 2),
        )) {
          provider.setError('v_move_date'.tr());
          return;
        }
        if (!await provider.submitSiteConfiguration() || !context.mounted) {
          return;
        }
        AppNavigator.pushRoute(
          context,
          MaterialPageRoute(builder: (_) => const OfficeShiftingSurveyScreen()),
        );
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OfficeCard(
            child: Column(
              children: [
                OfficeInputField(
                  label: 'office_from'.tr(),
                  controller: provider.fromController,
                  leading: Image.asset(CommonImages.map_icon),
                  // Same current-location affordances as Home Shifting:
                  // a spinner while detecting, and the GPS error inline.
                  trailing: provider.isLocatingCurrentLocation
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : _MapPickerButton(
                          onTap: () => _pickOnMap(context, provider, true),
                        ),
                  readOnly: true,
                  onTap: () => _searchLocation(context, provider, true),
                  validationEnabled:
                      _validationSubmitted ||
                      provider.currentLocationError != null,
                  validator: (value) =>
                      InputValidators.required(value, '') == null
                      ? null
                      : provider.currentLocationError ??
                            'Please select the pickup location',
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: MovezoDashedLine(
                    color: Color(0xFFCECECE),
                    thickness: 1.5,
                    dashLength: 10,
                    gapLength: 10,
                  ),
                ),
                OfficeInputField(
                  label: 'office_to'.tr(),
                  controller: provider.toController,
                  leading: Image.asset(CommonImages.map_icon),
                  trailing: _MapPickerButton(
                    onTap: () => _pickOnMap(context, provider, false),
                  ),
                  readOnly: true,
                  onTap: () => _searchLocation(context, provider, false),
                  validationEnabled: _validationSubmitted,
                  validator: (value) => InputValidators.required(
                    value,
                    'Please select the drop location',
                  ),
                ),
                const SizedBox(height: 10),
                OfficeTimeChoicePanel(
                  label: 'office_preferred_time'.tr(),
                  info: MovezoInfo.officeTimeSlot,
                  selected: provider.moveTime,
                  onSelected: (label, code) =>
                      provider.setMoveTime(label, code: code),
                ),
                const SizedBox(height: 10),
                OfficeDateChoicePanel(
                  label: 'office_preferred_move_date'.tr(),
                  info: MovezoInfo.officeMoveDate,
                  selected: provider.moveDate,
                  onSelected: provider.setMoveDate,
                  // At least two days ahead.
                  firstDayOffset: 2,
                ),
              ],
            ),
          ),
          const SizedBox(height: 21),
          Text(
            'office_site_contact'.tr(),
            style: officeText(12, FontWeight.w700),
          ),
          const SizedBox(height: 13),
          OfficeCard(
            child: Column(
              children: [
                OfficeInputField(
                  label: 'office_full_name'.tr(),
                  controller: provider.siteContactController,
                  leading: Image.asset(CommonImages.user),
                  validationEnabled: _validationSubmitted,
                  validator: _siteNameError,
                ),
                const SizedBox(height: 10),
                OfficeInputField(
                  label: 'office_phone'.tr(),
                  controller: provider.sitePhoneController,
                  leading: Image.asset(CommonImages.phone),
                  keyboardType: TextInputType.phone,
                  inputFormatters: IndianMobileTextFormatter.field,
                  validationEnabled: _validationSubmitted,
                  validator: InputValidators.mobileNumber,
                ),
                const SizedBox(height: 10),
                OfficeInputField(
                  label: 'office_crew_instructions'.tr(),
                  controller: provider.crewInstructionsController,
                  inputFormatters: [LengthLimitingTextInputFormatter(300)],
                  leading: Image.asset(CommonImages.chat_Square),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _searchLocation(
    BuildContext context,
    OfficeShiftingProvider provider,
    bool isPickup,
  ) async {
    final result = await AppNavigator.pushRoute<SelectedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => PlaceSearchScreen(
          title: isPickup ? 'From' : 'To',
          returnSelection: true,
          purpose: isPickup ? RecentAddressType.pickup : RecentAddressType.drop,
        ),
      ),
    );
    if (result == null) return;
    if (!context.mounted) return;
    await _openSiteDetails(
      context,
      provider,
      isPickup,
      result.address,
      result.latitude,
      result.longitude,
      pin: result.pincode,
      city: result.city,
      state: result.state,
    );
  }

  Future<void> _pickOnMap(
    BuildContext context,
    OfficeShiftingProvider provider,
    bool isPickup,
  ) async {
    final result = await AppNavigator.pushRoute<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenMapPicker(
          initialLatLng: LatLng(
            isPickup ? provider.fromLatitude : provider.toLatitude,
            isPickup ? provider.fromLongitude : provider.toLongitude,
          ),
          title: isPickup ? 'Pick-Up Location' : 'Drop Location',
          confirmButtonLabel: isPickup
              ? 'Confirm Pickup Location'
              : 'Confirm Drop Location',
          pinColor: isPickup ? officeBlue : RoutePointMarker.dropColor,
        ),
      ),
    );
    if (result == null) return;
    if (!context.mounted) return;
    await _openSiteDetails(
      context,
      provider,
      isPickup,
      result.address,
      result.latitude,
      result.longitude,
      pin: result.pincode,
      city: result.city,
      state: result.state,
    );
  }

  Future<void> _openSiteDetails(
    BuildContext context,
    OfficeShiftingProvider provider,
    bool isPickup,
    String address,
    double latitude,
    double longitude, {
    String pin = '',
    String city = '',
    String state = '',
  }) async {
    final result = await AppNavigator.pushRoute<OfficeSiteSelection>(
      context,
      MaterialPageRoute(
        builder: (_) => OfficeSiteDetailsScreen(
          initialSelection: OfficeSiteSelection(
            address: address,
            latitude: latitude,
            longitude: longitude,
            pin: pin,
            city: city,
            state: state,
          ),
          isPickup: isPickup,
        ),
      ),
    );
    if (result == null) return;
    if (isPickup) {
      provider.setFromLocation(
        result.address,
        result.latitude,
        result.longitude,
        pin: result.pin,
        city: result.city,
        state: result.state,
      );
      provider.pickupOfficeFlatNo = result.officeFlatNo;
      provider.pickupBuildingTower = result.buildingTower;
      provider.pickupLiftAvailable = result.liftAvailable;
      provider.pickupFloorNumber = result.floorNumber;
    } else {
      provider.setToLocation(
        result.address,
        result.latitude,
        result.longitude,
        pin: result.pin,
        city: result.city,
        state: result.state,
      );
      provider.dropOfficeFlatNo = result.officeFlatNo;
      provider.dropBuildingTower = result.buildingTower;
      provider.dropLiftAvailable = result.liftAvailable;
      provider.dropFloorNumber = result.floorNumber;
      provider.dropBuildingAccessTime = result.buildingAccessTime;
    }
  }
}

class _MapPickerButton extends StatelessWidget {
  const _MapPickerButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Image.asset(CommonImages.GPS_icon, width: 22, height: 22),
  );
}

String? _siteNameError(String? value) =>
    InputValidators.required(value, 'Please enter the site contact name') ??
    InputValidators.personName(value, 'v_contact_name'.tr(), max: 50);
