import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utils/app_logger.dart';
import '../../../routes/app_navigator.dart';
import '../../../routes/app_pages.dart';
import '../../fare estimation/provider/fare_estimation_provider.dart';
import '../../fare estimation/screens/fare_estimation_screen.dart';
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

/// Book Again: prices [order]'s details afresh and opens Vehicle Selection with
/// the same route and vehicle, so the new fare shows before Find Driver. Missing
/// shipment details open Add More Details with the known ones filled in.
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

  final available = estimate.vehicles.any(
    (vehicle) =>
        vehicle.vehicleClass == details.vehicleClass &&
        !vehicle.hasNoDriversNearby,
  );
  if (!available) say('rebook_choose_vehicle'.tr());
  String? known(String value) => value.isEmpty ? null : value;
  await AppNavigator.pushRoute(
    context,
    MaterialPageRoute(
      builder: (_) => VehicleSelectionScreen(
        estimate: estimate,
        request: request,
        initialVehicleClass: available ? details.vehicleClass : null,
        receiverName: details.receiverName,
        receiverPhone: details.receiverPhone,
        senderName: known(details.senderName),
        senderPhone: known(details.senderPhone),
      ),
    ),
  );
}
