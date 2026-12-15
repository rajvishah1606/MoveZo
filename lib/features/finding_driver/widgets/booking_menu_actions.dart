import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/utlis/input_validators.dart';
import '../../../core/widgets/movezo_confirm_dialog.dart';
import '../../../routes/app_navigator.dart';
import '../../dashboard/navigation/dashboard_navigation.dart';
import '../../livetracking/model/tracking_share.dart';
import '../../order/provider/orders_provider.dart';
import '../../profile/provider/profile_provider.dart';
import '../provider/finding_driver_provider.dart';
import '../screens/change_drop_screen.dart';
import '../screens/finding_driver_screen.dart';
import '../../order/rebook/booked_shipment.dart';
import '../../home/model/booking_route.dart';
import '../../home/screens/route_place_screen.dart';
import 'cancel_booking_sheets.dart';

/// Three-dot menu actions shared by Finding Driver and Live Tracking (P-10).
/// Each asks for confirmation, calls the API through
/// [FindingDriverProvider], and reports the result in a snackbar.

/// Cancel search (Finding Driver) / Cancel shipment (Live Tracking):
/// 1. "Please choose a reason for cancellation" sheet → Submit.
///    * While searching that is all: the search is cancelled with the reason
///      and optional comment, and the customer returns Home.
/// 2. After a driver is assigned, "Sorry to hear about that, NAME" sheet:
///    * **Cancel, anyway** → `cancelBooking(reason, note)` and back to Home.
///    * **Get Another Driver** (instant trip) → cancel + re-book the same
///      estimate/vehicle (`requestAnotherDriver`) and show Finding Driver
///      again; for shifting (no re-book) **Keep booking** just closes.
Future<void> cancelBookingFromMenu(
  BuildContext context, {
  required bool searching,
}) async {
  final socket = context.read<FindingDriverProvider>();
  // A trip opened from My Orders or a push (e.g. an assigned Scheduled
  // booking) may not know its booking id yet: find it before asking.
  await _ensureLoadId(context, socket);
  if (!context.mounted) return;
  final picked = await showCancelReasonSheet(
    context,
    searching: searching,
    // An instant booking is free to cancel while it can still be cancelled
    // (until the partner arrives). Shifting moves have their own terms.
    free:
        socket.shiftingBookingId == null &&
        socket.canCancel &&
        !socket.partnerAtPickup,
  );
  if (picked == null || !context.mounted) return;
  final canRebook = !searching && socket.canGetAnotherDriver;
  final choice = searching
      ? CancelRetainChoice.cancelAnyway
      : await showCancelRetainSheet(
          context,
          customerName: _customerName(context),
          bodyKey: canRebook ? 'cancel_retain_body' : 'cancel_retain_body_keep',
          keepLabelKey: canRebook
              ? 'cancel_get_another_driver'
              : 'keep_booking',
          free:
              socket.shiftingBookingId == null &&
              socket.canCancel &&
              !socket.partnerAtPickup,
        );
  if (!context.mounted) return;
  if (choice == CancelRetainChoice.cancelAnyway) {
    await _ensureLoadId(context, socket);
    final ok = await socket.cancelBooking(
      reason: picked.reason,
      note: picked.note,
    );
    if (!context.mounted) return;
    if (!ok) return _showError(context, socket);
    unawaited(context.read<OrdersProvider>().loadOrders(refresh: true));
    await showCancelSuccessDialog(context);
    if (!context.mounted) return;
    DashboardNavigation.returnToHome(context);
    return;
  }
  if (!canRebook || choice != CancelRetainChoice.keepBooking) return;
  final ok = await socket.requestAnotherDriver(
    reason: picked.reason,
    note: picked.note,
  );
  if (!context.mounted) return;
  if (!ok) return _showError(context, socket);
  _snack(context, 'finding_another_driver'.tr());
  AppNavigator.pushReplacementRoute(
    context,
    MaterialPageRoute(builder: (_) => const FindingDriverScreen()),
  );
}

/// Makes sure [socket] knows the booking id Cancel needs. It is missing when
/// the trip was opened from My Orders or a push instead of the booking flow:
/// it is then read from the order's list data, else from the trip details.
Future<void> _ensureLoadId(
  BuildContext context,
  FindingDriverProvider socket,
) async {
  if (socket.loadId != null || socket.shiftingBookingId != null) return;
  final orders = context.read<OrdersProvider>();
  final order = orders.activeOrder;
  String? idIn(Map<String, dynamic> data) {
    final load = data['load'];
    final id = data['loadId'] ?? (load is Map ? load['id'] : null);
    final text = id?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  // Only an order of the trip on screen: another active order is not it.
  final sameTrip =
      order != null && (socket.tripId == null || socket.tripId == order.tripId);
  socket.setLoadId(sameTrip ? idIn(order.raw) : null);
  if (socket.loadId != null) return;
  final tripId = socket.tripId ?? order?.tripId;
  if (tripId == null) return;
  final trip = await orders.fetchTripDetails(tripId);
  if (trip == null) return;
  socket.applyTripSnapshot({...trip, 'tripId': tripId});
  if (socket.loadId != null) return;
  // After the app was closed only the Order ID says which booking it is.
  final loadId = await confirmedLoadIdOf(trip, fetchLoad: socket.fetchLoad);
  if (socket.tripId == null || socket.tripId == tripId) {
    socket.setLoadId(loadId);
  }
}

/// Tells the customer their booking was cancelled by the driver or Movezo,
/// then returns Home.
Future<void> showBookingCancelledByOther(
  BuildContext context, {
  bool noDriver = false,
}) async {
  await showMovezoConfirmDialog(
    context,
    title: (noDriver ? 'no_driver_accepted_title' : 'booking_cancelled_title')
        .tr(),
    message: (noDriver ? 'no_driver_accepted_body' : 'booking_cancelled_body')
        .tr(),
    confirmLabel: 'booking_cancelled_home'.tr(),
    canPop: false,
    dialogKey: const ValueKey('booking-cancelled-dialog'),
    confirmKey: const ValueKey('booking-cancelled-ok'),
  );
  if (context.mounted) DashboardNavigation.returnToHome(context);
}

String? _customerName(BuildContext context) {
  try {
    final name = context.read<ProfileProvider>().fullName.trim();
    return name.isEmpty ? null : name;
  } on ProviderNotFoundException {
    return null;
  }
}

/// Share live tracking (Finding Driver). Links are made per trip, and a
/// trip exists only once a driver is assigned, so while searching this
/// explains when the link will be available.
Future<void> shareTrackingFromMenu(BuildContext context) async {
  final socket = context.read<FindingDriverProvider>();
  final tripId = socket.tripId;
  if (tripId == null) {
    _snack(context, 'share_tracking_after_assign'.tr());
    return;
  }
  final trip = await context.read<OrdersProvider?>()?.fetchTripDetails(tripId);
  final link = trackingLinkFrom(trip);
  if (!context.mounted) return;
  if (trip != null) socket.applyTripSnapshot(trip);
  await SharePlus.instance.share(
    ShareParams(
      subject: 'action_share_title'.tr(),
      text: trackingShareText(orderLabel: socket.orderLabel, link: link),
    ),
  );
}

/// Change pickup location (Finding Driver): pick a place, confirm, update.
Future<void> changePickupFromMenu(BuildContext context) async {
  final start = context.read<FindingDriverProvider>().trackingRoute?.pickup;
  final place = await editRoutePlace(
    context,
    place: start == null
        ? const RoutePlace()
        : RoutePlace(
            address: start.address,
            lat: start.lat,
            lng: start.lng,
            pin: start.pin,
          ),
    kind: RoutePlaceKind.pickup,
  );
  if (place == null || !context.mounted) return;
  final picked = (
    address: place.fullAddress,
    latitude: place.lat!,
    longitude: place.lng!,
    pincode: place.pin,
    city: place.city,
  );
  final booking = context.read<FindingDriverProvider>();
  final route = booking.trackingRoute;
  final current = route?.pickup;
  // A house number added to the same place is still a change.
  if (current != null &&
      current.address == picked.address &&
      InputValidators.isSamePlace(
        current.lat,
        current.lng,
        picked.latitude,
        picked.longitude,
      )) {
    return _snack(context, 'v_pickup_unchanged'.tr());
  }
  final drop = route?.drop;
  if (drop != null &&
      InputValidators.isDropTooClose(
        picked.latitude,
        picked.longitude,
        drop.lat,
        drop.lng,
      )) {
    return _snack(context, 'v_drop_too_close'.tr());
  }
  final confirmed = await _confirm(
    context,
    title: 'change_pickup_title'.tr(),
    body: 'change_pickup_body'.tr(args: [picked.address]),
    confirm: 'confirm_change'.tr(),
  );
  if (!confirmed || !context.mounted) return;
  final ok = await booking.changePickupLocation(
    address: picked.address,
    latitude: picked.latitude,
    longitude: picked.longitude,
    pin: picked.pincode,
    city: picked.city,
  );
  if (!context.mounted) return;
  if (!ok) return _showError(context, booking);
  _snack(context, 'pickup_location_updated'.tr());
}

/// Change drop location (Finding Driver, Live Tracking). [currentFare] is
/// shown when the booking's own quote is not known.
Future<void> changeDropFromMenu(BuildContext context, {String? currentFare}) =>
    AppNavigator.pushRoute<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeDropScreen(currentFare: currentFare),
      ),
    );

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
}) => showMovezoConfirmDialog(
  context,
  title: title,
  message: body,
  cancelLabel: 'keep_booking'.tr(),
  confirmLabel: confirm,
  cancelKey: const ValueKey('booking-action-keep'),
  confirmKey: const ValueKey('booking-action-confirm'),
);

void _showError(BuildContext context, FindingDriverProvider socket) {
  final error = socket.bookingActionError;
  _snack(
    context,
    error == null
        ? 'booking_action_failed'.tr()
        : error == 'booking_not_ready' ||
              error == 'reprice_failed' ||
              error == 'cancel_unavailable_pickup_otp_verified' ||
              error == 'cancel_unavailable_trip_in_progress' ||
              error == 'destination_change_unavailable' ||
              error == FindingDriverProvider.locationLockedErrorKey ||
              error == 'cancel_not_allowed_after_arrival' ||
              error == 'cancel_no_longer_possible' ||
              error == 'cancel_not_allowed_after_search_again'
        ? error.tr()
        : error,
  );
}

void _snack(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
