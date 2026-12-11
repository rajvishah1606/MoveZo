import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/vehicle_category.dart';
import '../../../core/widgets/movezo_confirm_dialog.dart';
import '../../../routes/app_navigator.dart';
import '../../../routes/app_pages.dart';
import '../../fare estimation/provider/fare_estimation_provider.dart';
import '../../fare estimation/screens/fare_estimation_screen.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../finding_driver/screens/finding_driver_screen.dart';
import '../../finding_driver/widgets/fare_summary_sheet.dart';
import '../../vehicle selection/provider/vehicle_selection_provider.dart';
import '../../vehicle selection/screens/vehicle_selection_screen.dart';
import '../provider/orders_provider.dart';
import 'booking_memory.dart';
import 'rebook_details.dart';

/// Gathers the details of [order]. Server values win; a booking remembered on
/// this phone fills the gaps (it wins outright when its load ID matches).
Future<RebookDetails> loadRebookDetails(
  ShipmentOrder order, {
  ApiService? apiService,
}) async {
  final api = apiService ?? ApiService();

  Future<Map<String, dynamic>?> fetch(String url) async {
    try {
      final response = await api.get(url, requiresAuth: true);
      final data = response is Map ? response['data'] ?? response : null;
      return data is Map ? Map<String, dynamic>.from(data) : null;
    } catch (error) {
      AppLogger.debug('Book Again could not load $url: $error');
      return null;
    }
  }

  final tripId = order.tripId;
  final trip = tripId == null
      ? null
      : await fetch(ApiEndpoints.tripDetails(tripId));
  final server = [?trip, order.raw];
  final loadIds = {
    for (final body in server)
      for (final id in [
        body['loadId'],
        if (body['load'] is Map) (body['load'] as Map)['id'],
      ])
        if (id != null) '$id',
  };
  final load = loadIds.isEmpty
      ? null
      : await fetch(ApiEndpoints.load(loadIds.first));
  if (load != null) server.add(load);

  final exact = await BookingMemory.byLoadId(loadIds);
  if (exact != null) return RebookDetails.from([exact, ...server]);

  final found = RebookDetails.from(server);
  final similar = found.pickup == null || found.drop == null
      ? null
      : await BookingMemory.byRoute(
          found.pickup!,
          found.drop!,
          vehicleClass: found.vehicleClass,
        );
  return similar == null ? found : RebookDetails.from([...server, similar]);
}

/// Book Again: prices [order]'s details afresh and, once the customer confirms
/// the new fare, searches for a driver. Anything missing sends the customer to
/// the matching booking step with the known details filled in.
Future<void> bookAgain(
  BuildContext context,
  ShipmentOrder order, {
  ApiService? apiService,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  void say(String message) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  final details = await loadRebookDetails(order, apiService: apiService);
  // The customer left this page: do not book behind their back.
  if (!context.mounted) return;

  if (details.shiftingType != null) {
    await AppNavigator.push(
      context,
      details.shiftingType == 'office'
          ? Routes.officeShifting
          : Routes.homeShifting,
    );
    return;
  }
  if (!details.hasRoute) {
    say('rebook_details_missing'.tr());
    return;
  }
  if (!details.isComplete) {
    say('rebook_complete_details'.tr());
    final pickup = details.pickup!;
    final drop = details.drop!;
    await AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => FareEstimationScreen(
          pickupAddress: pickup.address,
          dropAddress: drop.address,
          pickupLatLng: LatLng(pickup.lat, pickup.lng),
          dropLatLng: LatLng(drop.lat, drop.lng),
          pickupPin: pickup.pin,
          dropPin: drop.pin,
          stops: details.stops,
          initialReceiverName: details.receiverName,
          initialReceiverPhone: details.receiverPhone,
        ),
      ),
    );
    return;
  }

  final request = details.toRequest();
  final pricing = FareEstimationProvider(apiService: apiService);
  final priced = await pricing.estimate(request);
  final estimate = pricing.estimateResponse;
  final priceError = pricing.estimateError;
  pricing.dispose();
  if (!context.mounted) return;
  if (!priced || estimate == null) {
    say(priceError ?? 'rebook_failed'.tr());
    return;
  }

  final quote = estimate.vehicles
      .where(
        (vehicle) =>
            vehicle.vehicleClass == details.vehicleClass &&
            !vehicle.hasNoDriversNearby,
      )
      .firstOrNull;
  if (quote == null) {
    say('rebook_choose_vehicle'.tr());
    await AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => VehicleSelectionScreen(
          estimate: estimate,
          request: request,
          receiverName: details.receiverName,
          receiverPhone: details.receiverPhone,
        ),
      ),
    );
    return;
  }

  // The fare may have changed, and every booking needs the goods declaration.
  final fare = FareSummary.fromQuote(quote).payable;
  final confirmed = await showMovezoConfirmDialog(
    context,
    title: 'book_again'.tr(),
    message: 'rebook_confirm_message'.tr(
      args: [
        vehicleCategoryLabel(quote.vehicleClass) ?? quote.vehicleClass,
        fare.toStringAsFixed(fare == fare.roundToDouble() ? 0 : 2),
      ],
    ),
    cancelLabel: 'cancel'.tr(),
    confirmLabel: 'rebook_find_driver'.tr(),
  );
  if (!confirmed || !context.mounted) return;

  final tracking = context.read<FindingDriverProvider>();
  tracking.prepareBooking(
    estimate,
    vehicleClass: quote.vehicleClass,
    vehicleName: vehicleCategoryLabel(quote.vehicleClass),
    receiverName: details.receiverName,
    receiverPhone: details.receiverPhone,
    senderName: details.senderName,
    senderPhone: details.senderPhone,
    request: request,
  );
  // Listen before booking, so no immediate status update is missed.
  if (!await tracking.connect()) {
    say(tracking.socketError ?? 'rebook_failed'.tr());
    return;
  }
  if (!context.mounted) return;

  final booking = VehicleSelectionProvider(
    estimate: estimate,
    apiService: apiService,
  )..selectVehicle(quote.vehicleClass);
  final booked = await booking.chooseVehicle();
  final loadId = booking.loadId;
  final bookingError = booking.findDriverError;
  booking.dispose();
  if (!booked) {
    say(bookingError ?? 'rebook_failed'.tr());
    return;
  }
  tracking.setLoadId(loadId);
  await BookingMemory.remember(
    request: request,
    vehicleClass: quote.vehicleClass,
    loadId: loadId,
    senderName: details.senderName,
    senderPhone: details.senderPhone,
  );

  // The load now exists, so show the search even if this page was closed.
  final navigator =
      AppNavigator.navigatorKey.currentContext ??
      (context.mounted ? context : null);
  if (navigator == null || !navigator.mounted) return;
  AppNavigator.popToFirst(navigator);
  await AppNavigator.pushRoute(
    navigator,
    MaterialPageRoute(builder: (_) => const FindingDriverScreen()),
  );
}
