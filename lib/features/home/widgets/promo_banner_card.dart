import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../booking_flow.dart';
import '../model/booking_route.dart';
import '../screens/route_place_screen.dart';
import '../provider/home_provider.dart';
import '../provider/vehicle_banner_provider.dart';
import 'first_booking_offer_popup.dart';
import 'home_banner_image.dart';

/// First (top) Home banner: the first banner from
/// `GET /vehicle-banners?page=1&limit=20` (`banner1Url`); tapping it opens the
/// first-booking offer popup. Hidden when the API has none.
class PromoBannerCard extends StatelessWidget {
  const PromoBannerCard({super.key});

  /// Book Now: picks whatever is missing, pickup first and then drop, then
  /// continues to Add More Details (as Find Vehicle does). Backing out of
  /// either search stops the flow.
  Future<void> _bookNow(BuildContext context) async {
    final booked = await showFirstBookingOfferPopup(context);
    if (booked != true || !context.mounted) return;
    final home = context.read<HomeProvider>();

    for (final kind in const [RoutePlaceKind.pickup, RoutePlaceKind.drop]) {
      final route = home.route;
      final index = kind == RoutePlaceKind.pickup ? 0 : route.places.length - 1;
      if (route.places[index].isSet) continue;
      final place = await editRoutePlace(
        context,
        place: route.places[index],
        kind: kind,
      );
      if (place == null || !context.mounted) return;
      home.applyRoute(home.route.replace(index, place));
    }

    // Both places chosen: carry on as Find Vehicle does.
    if (!context.mounted) return;
    await openAddMoreDetails(context, home);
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
