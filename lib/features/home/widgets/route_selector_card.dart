import 'package:movezo/core/constants/common_images.dart';
import '../../../core/constants/common_font.dart';
import 'package:movezo/core/widgets/inline_field_validation.dart';
import 'package:movezo/core/widgets/movezo_dashed_line.dart';
import 'package:movezo/features/address/model/recent_address_model.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:flutter/material.dart';
import '../../../core/utlis/input_validators.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/color_constant.dart';
import '../../../services/screens/place_search_screen.dart';
import '../../fare estimation/provider/fare_estimation_provider.dart';
import '../../fare estimation/screens/fare_estimation_screen.dart';
import '../../fare estimation/screens/schedule_pickup_screen.dart';
import '../provider/home_provider.dart';
import '../screens/add_stops_screen.dart';

// UPDATE THIS IMPORT PATH TO WHERE YOUR PlaceSearchScreen IS LOCATED

class RouteSelectorCard extends StatefulWidget {
  const RouteSelectorCard({super.key});
  @override
  State<RouteSelectorCard> createState() => _RouteSelectorCardState();
}

class _RouteSelectorCardState extends State<RouteSelectorCard> {
  bool _validationSubmitted = false;

  static bool _hasRoute(HomeProvider home) =>
      home.pickupLatitude != null &&
      home.pickupLongitude != null &&
      home.dropLatitude != null &&
      home.dropLongitude != null;

  /// Says so when the drop is within 1 km of the pickup.
  bool _dropTooClose(BuildContext context, HomeProvider home) {
    final tooClose = InputValidators.isDropTooClose(
      home.pickupLatitude!,
      home.pickupLongitude!,
      home.dropLatitude!,
      home.dropLongitude!,
    );
    if (tooClose) _showLocationError(context, 'v_drop_too_close'.tr());
    return tooClose;
  }

  /// Validates the route, then opens Add More Details (Fare Estimation) so the
  /// customer completes receiver/shipment details before Vehicle Selection.
  void _findVehicle(BuildContext context, HomeProvider homeState) {
    setState(() => _validationSubmitted = true);
    if (!_hasRoute(homeState)) return;
    if (_dropTooClose(context, homeState)) return;
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => FareEstimationScreen(
          pickupAddress: homeState.pickupLocationController.text,
          pickupLatLng: LatLng(
            homeState.pickupLatitude!,
            homeState.pickupLongitude!,
          ),
          pickupPin: homeState.pickupPin,
          dropAddress: homeState.dropLocationController.text,
          dropLatLng: LatLng(homeState.dropLatitude!, homeState.dropLongitude!),
          dropPin: homeState.dropPin,
        ),
      ),
    );
  }

  /// Schedule flow: validates the route, asks for a day and a 2-hour pickup
  /// slot, then continues through the instant flow (Fare Estimation -> Vehicle
  /// Selection -> Finding Driver) with the slot's start as `scheduledAt`.
  Future<void> _scheduleVehicle(
    BuildContext context,
    HomeProvider homeState,
  ) async {
    setState(() => _validationSubmitted = true);
    if (!_hasRoute(homeState)) return;
    if (_dropTooClose(context, homeState)) return;

    final scheduledAt = await pickDeliverySlot(
      context,
      pickupAddress: homeState.pickupLocationController.text,
      dropAddress: homeState.dropLocationController.text,
    );
    if (scheduledAt == null || !context.mounted) return;

    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => FareEstimationScreen(
          pickupAddress: homeState.pickupLocationController.text,
          pickupLatLng: LatLng(
            homeState.pickupLatitude!,
            homeState.pickupLongitude!,
          ),
          pickupPin: homeState.pickupPin,
          dropAddress: homeState.dropLocationController.text,
          dropLatLng: LatLng(homeState.dropLatitude!, homeState.dropLongitude!),
          dropPin: homeState.dropPin,
          scheduledAt: scheduledAt,
        ),
      ),
    );
  }

  void _showLocationError(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) {
    final homeState = context.watch<HomeProvider>();
    final fareState = context.watch<FareEstimationProvider>();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Pickup Field ("From")
          // GestureDetector(
          //   onTap: () async {
          //     final result = await AppNavigator.pushRoute<Map<String, dynamic>>(
          //       context,
          //       MaterialPageRoute(
          //         builder: (_) => PlaceSearchScreen(title: "from_label".tr()),
          //       ),
          //     );
          //
          //     if (result != null) {
          //       final String address = result['address'];
          //       final double? lat = result['latitude'];
          //       final double? lng = result['longitude'];
          //
          //       // 1. Set text into controller
          //       homeState.pickupLocationController.text = address;
          //
          //       // 2. Pass lat/lng to your provider to drop a pinpoint on the map
          //       if (lat != null && lng != null) {
          //         // Example call (adjust according to your HomeProvider method name):
          //         // homeState.setPickupLocationOnMap(lat, lng, address);
          //       }
          //     }
          //   },
          //   child: AbsorbPointer(
          //     child: _buildInputField(
          //       controller: homeState.pickupLocationController,
          //       label: "from_label".tr(),
          //       hintText: "Swastik Char Rasta",
          //       trailing: IconButton(
          //         icon: const Icon(
          //           Icons.my_location,
          //           color: Color(0xFF2563EB),
          //         ),
          //         onPressed: () {
          //           context.read<HomeProvider>().getCurrentLocation();
          //         },
          //       ),
          //
          //     ),
          //   ),
          // ),
          _buildInputField(
            fieldKey: const ValueKey('pickup-route-field'),
            context: context,
            controller: homeState.pickupLocationController,
            label: "from_label".tr(),
            hintText: "Current location",
            externalError: homeState.currentLocationError,

            onTap: () async {
              final result = await AppNavigator.pushRoute<Map<String, dynamic>>(
                context,
                MaterialPageRoute(
                  builder: (_) => PlaceSearchScreen(
                    title: "from_label".tr(),
                    purpose: RecentAddressType.pickup,
                  ),
                ),
              );

              if (result != null) {
                homeState.setPickupLocation(
                  address: result["address"]?.toString() ?? '',
                  latitude: (result['latitude'] as num?)?.toDouble() ?? 0,
                  longitude: (result['longitude'] as num?)?.toDouble() ?? 0,
                  pin: result['pincode']?.toString() ?? '',
                  city: result['city']?.toString() ?? '',
                );
              }
            },

            trailing: homeState.isLocatingPickup
                ? const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    icon: Image.asset(
                      CommonImages.GPS_icon,
                      color: const Color(0xff2563EB),
                    ),
                    onPressed: () {
                      context.read<HomeProvider>().useCurrentLocation();
                    },
                  ),
          ),

          const SizedBox(height: 12),

          // Middle Row: Swap Button + Dashed Line + Add Stop
          Row(
            children: [
              // Swap Button
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    // Swap logic
                    final temp = homeState.pickupLocationController.text;
                    homeState.pickupLocationController.text =
                        homeState.dropLocationController.text;
                    homeState.dropLocationController.text = temp;
                  },
                  icon: const Icon(
                    Icons.swap_vert,
                    size: 20,
                    color: Colors.black,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Dashed Line
              const Expanded(child: MovezoDashedLine()),
              const SizedBox(width: 12),
              // Add Stop Button
              GestureDetector(
                onTap: () {
                  homeState.prepareStopEditor();
                  AppNavigator.pushRoute(
                    context,
                    MaterialPageRoute(builder: (_) => const AddStopsScreen()),
                  );
                },
                child: Text(
                  "add_stop".tr(),
                  style: const TextStyle(
                    fontSize: Fonts.sizeBold,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Drop Field ("To")
          _buildInputField(
            fieldKey: const ValueKey('drop-route-field'),
            context: context,
            controller: homeState.dropLocationController,
            label: "to_label".tr(),
            hintText: "drop_location_hint".tr(),

            onTap: () async {
              final result = await AppNavigator.pushRoute<Map<String, dynamic>>(
                context,
                MaterialPageRoute(
                  builder: (_) => PlaceSearchScreen(
                    title: "to_label".tr(),
                    purpose: RecentAddressType.drop,
                  ),
                ),
              );

              if (result != null) {
                homeState.dropLocationController.text = result["address"];
                // save latitude & longitude if needed
              }
            },
          ),

          // GestureDetector(
          //   onTap: () async {
          //     final result = await AppNavigator.pushRoute<Map<String, dynamic>>(
          //       context,
          //       MaterialPageRoute(
          //         builder: (_) => PlaceSearchScreen(title: "to_label".tr()),
          //       ),
          //     );
          //
          //     if (result != null) {
          //       final String address = result['address'];
          //       final double? lat = result['latitude'];
          //       final double? lng = result['longitude'];
          //
          //       // 1. Set text into controller
          //       homeState.dropLocationController.text = address;
          //
          //       // 2. Pass lat/lng to your provider to drop a pinpoint on the map
          //       if (lat != null && lng != null) {
          //         // Example call (adjust according to your HomeProvider method name):
          //         // homeState.setDropLocationOnMap(lat, lng, address);
          //       }
          //     }
          //   },
          //   child: AbsorbPointer(
          //     child: _buildInputField(
          //       controller: homeState.dropLocationController,
          //       label: "to_label".tr(),
          //       hintText: "Airport Road",
          //     ),
          //   ),
          // ),
          const SizedBox(height: 16),

          // Bottom Action Buttons
          Row(
            children: [
              // Find Vehicle Button
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: Container(
                    foregroundDecoration: _hasRoute(homeState)
                        ? null
                        : BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                    decoration: BoxDecoration(
                      gradient: primaryGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ElevatedButton.icon(
                      key: const ValueKey('home-find-vehicle'),
                      // Disabled until From and To are both chosen.
                      onPressed: _hasRoute(homeState)
                          ? () => _findVehicle(context, homeState)
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon:
                          fareState.isEstimating ||
                              fareState.isLoadingGoodsTypes
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorWhite,
                              ),
                            )
                          : Image.asset(
                              CommonImages.search_icon,
                              color: colorWhite,
                              height: 25,
                              width: 25,
                            ),
                      label: Text(
                        "find_vehicle".tr(),
                        style: TextStyle(
                          color: colorWhite,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Schedule / Calendar Button
              Container(
                height: 54,
                width: 54,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: Image.asset(
                    CommonImages.calendar_icon,
                    color: colorWhite,
                    height: 25,
                    width: 25,
                  ),
                  onPressed:
                      fareState.isEstimating || fareState.isLoadingGoodsTypes
                      ? null
                      : () => _scheduleVehicle(context, homeState),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Reusable Input Field Widget
  Widget _buildInputField({
    required Key fieldKey,
    required BuildContext context,
    required TextEditingController controller,
    required String label,
    required String hintText,
    required VoidCallback onTap,
    Widget? trailing,
    String? externalError,
  }) {
    final home = context.read<HomeProvider>();
    final pickup = controller == home.pickupLocationController;
    return InlineFieldValidation(
      enabled: _validationSubmitted || (pickup && externalError != null),
      listenable: home,
      validator: () {
        if (pickup && externalError != null) return externalError;
        return (pickup
                ? home.pickupLatitude == null || home.pickupLongitude == null
                : home.dropLatitude == null || home.dropLongitude == null)
            ? (pickup
                  ? 'Please select a pickup location'
                  : 'Please select a drop location')
            : null;
      },
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          key: fieldKey,
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F7F9),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Image.asset(CommonImages.map_icon, width: 26, height: 26),

              //const Icon(Icons.location_on_outlined, size: 26),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colorPlaceHolder,
                        fontSize: Fonts.sizeRegular,
                        height: 1.2,
                      ),
                    ),

                    const SizedBox(height: 2),

                    // Display-only value; a Text with natural line height
                    // avoids clipping descenders and Indic glyphs.
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: controller,
                      builder: (context, value, _) {
                        final isEmpty = value.text.trim().isEmpty;
                        return Text(
                          isEmpty ? hintText : value.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isEmpty
                                ? colorPlaceHolder
                                : colorregulartext,
                            fontSize: 16,
                            height: 1.3,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              if (trailing != null) ...[
                const SizedBox(width: 8),
                SizedBox(width: 40, height: 40, child: trailing),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
