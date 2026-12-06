import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/utlis/input_validators.dart';
import '../../../routes/app_navigator.dart';
import '../../../services/screens/place_search_screen.dart';
import '../../address/model/recent_address_model.dart';
import '../../fare estimation/screens/fare_estimation_screen.dart';
import '../provider/home_provider.dart';
import '../provider/vehicle_banner_provider.dart';
import 'first_booking_offer_popup.dart';
import 'home_banner_image.dart';

/// First (top) Home banner: the first banner from
/// `GET /vehicle-banners?page=1&limit=20` (`banner1Url`); tapping it opens the
/// first-booking offer popup. Hidden when the API has none.
class PromoBannerCard extends StatelessWidget {
  const PromoBannerCard({super.key});

  static bool _hasPickup(HomeProvider h) =>
      h.pickupLatitude != null && h.pickupLongitude != null;

  static bool _hasDrop(HomeProvider h) =>
      h.dropLatitude != null && h.dropLongitude != null;

  /// Book Now: picks whatever is missing, pickup first and then drop, then
  /// continues to Add More Details (as Find Vehicle does). Backing out of
  /// either search stops the flow.
  Future<void> _bookNow(BuildContext context) async {
    final booked = await showFirstBookingOfferPopup(context);
    if (booked != true || !context.mounted) return;
    final home = context.read<HomeProvider>();

    if (!_hasPickup(home)) {
      final result = await AppNavigator.pushRoute<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (_) => PlaceSearchScreen(
            title: 'from_label'.tr(),
            purpose: RecentAddressType.pickup,
          ),
        ),
      );
      if (!context.mounted) return;
      // The search runs its own save step and writes the pickup into Home
      // itself (it returns no result), so read the outcome from Home.
      if (result != null) {
        home.setPickupLocation(
          address: result['address']?.toString() ?? '',
          latitude: (result['latitude'] as num?)?.toDouble() ?? 0,
          longitude: (result['longitude'] as num?)?.toDouble() ?? 0,
          pin: result['pincode']?.toString() ?? '',
          city: result['city']?.toString() ?? '',
        );
      }
      if (!_hasPickup(home)) return;
    }

    if (!_hasDrop(home)) {
      final result = await AppNavigator.pushRoute<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (_) => PlaceSearchScreen(
            title: 'to_label'.tr(),
            purpose: RecentAddressType.drop,
          ),
        ),
      );
      if (!context.mounted) return;
      if (result != null) {
        home.dropLocationController.text = result['address'];
      }
      if (!_hasDrop(home)) return;
    }

    // Both places chosen: carry on as Find Vehicle does.
    if (!_hasPickup(home) || !_hasDrop(home) || !context.mounted) return;
    if (InputValidators.isDropTooClose(
      home.pickupLatitude!,
      home.pickupLongitude!,
      home.dropLatitude!,
      home.dropLongitude!,
    )) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('v_drop_too_close'.tr()),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    await AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => FareEstimationScreen(
          pickupAddress: home.pickupLocationController.text,
          pickupLatLng: LatLng(home.pickupLatitude!, home.pickupLongitude!),
          pickupPin: home.pickupPin,
          dropAddress: home.dropLocationController.text,
          dropLatLng: LatLng(home.dropLatitude!, home.dropLongitude!),
          dropPin: home.dropPin,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleBannerProvider>();
    return HomeBannerImage(
      banner: provider.primaryBanner,
      isLoading: !provider.hasLoaded,
      onTap: () => _bookNow(context),
    );
  }
}
