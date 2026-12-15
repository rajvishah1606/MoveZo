import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../routes/app_navigator.dart';
import '../fare estimation/screens/fare_estimation_screen.dart';
import '../vehicle selection/provider/vehicle_selection_provider.dart';
import 'model/booking_route.dart';
import 'provider/home_provider.dart';

/// Says what is wrong with Home's route; true when it can be booked.
bool checkHomeRoute(BuildContext context, HomeProvider home) {
  final error = home.route.errorKey;
  if (error == null) return true;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(error.tr()), behavior: SnackBarBehavior.floating),
    );
  return false;
}

/// Opens Add More Details with Home's whole route: pickup, every stop and the
/// drop. Find Vehicle, Schedule ([scheduledAt]), the To field and the promo
/// banner all continue through here, so none of them can lose a stop.
Future<void> openAddMoreDetails(
  BuildContext context,
  HomeProvider home, {
  DateTime? scheduledAt,
}) async {
  if (!checkHomeRoute(context, home)) return;
  final route = home.route;
  final pickup = route.pickup.toPoint();
  final drop = route.drop.toPoint();
  final note = route.drop.instructions.trim();
  await AppNavigator.pushRoute(
    context,
    MaterialPageRoute(
      builder: (_) => FareEstimationScreen(
        pickupAddress: pickup.address,
        pickupLatLng: LatLng(pickup.lat, pickup.lng),
        pickupPin: pickup.pin,
        stops: [for (final stop in route.stops) stop.toStopPoint()],
        dropAddress: drop.address,
        dropLatLng: LatLng(drop.lat, drop.lng),
        dropPin: drop.pin,
        initialReceiverName: route.drop.name,
        initialReceiverPhone: route.drop.phone,
        // The estimate takes no instructions for the drop, so they go to the
        // crew in the note.
        initialNote: note.isEmpty ? '' : 'drop_note_prefix'.tr(args: [note]),
        scheduledAt: scheduledAt,
        onRouteChanged: (selection) => _keepOnHome(home, selection),
      ),
    ),
  );
}

/// Puts a route changed on Vehicle Selection back on Home, so going back and
/// on again prices the same places.
void _keepOnHome(HomeProvider home, VehicleSelectionProvider selection) {
  final request = selection.request;
  if (request == null) return;
  final before = home.route;
  // The request has no city or drop instructions; an unmoved place keeps them.
  RoutePlace keep(RoutePlace old, RoutePlace now) =>
      old.lat == now.lat && old.lng == now.lng
      ? now.copyWith(city: old.city, instructions: old.instructions)
      : now;
  final hasSender = selection.senderPhone.isNotEmpty;
  home.applyRoute(
    BookingRoute(
      pickup: keep(
        before.pickup,
        RoutePlace.fromPoint(
          request.pickup,
          name: hasSender ? selection.senderName : before.pickup.name,
          phone: hasSender ? selection.senderPhone : before.pickup.phone,
        ),
      ),
      stops: [for (final stop in request.stops) RoutePlace.fromPoint(stop)],
      drop: keep(
        before.drop,
        RoutePlace.fromPoint(
          request.drop,
          name: request.receiverName,
          phone: request.receiverPhone,
        ),
      ),
    ),
  );
}
