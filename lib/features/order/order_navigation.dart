import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../routes/app_navigator.dart';
import '../finding_driver/provider/finding_driver_provider.dart';
import '../finding_driver/screens/finding_driver_screen.dart';
import '../livetracking/screens/live_tracking_screen.dart';
import 'provider/orders_provider.dart';
import 'screens/completed_trip_details_screen.dart';
import 'screens/order_details_screen.dart';

/// Opens [order] the same way from My Orders and the Home Active Orders
/// section: delivered and cancelled trips show their details (no live
/// tracking), a booking still looking for a driver opens Finding Driver, and
/// every other status opens live tracking. Trip details are fetched first when
/// the order has a trip.
Future<void> openShipmentOrder(
  BuildContext context,
  ShipmentOrder order,
) async {
  if (order.isSearching) return _openSearch(context, order);
  final tripId = order.tripId;
  Map<String, dynamic>? details;
  if (tripId != null) {
    details = await context.read<OrdersProvider>().fetchTripDetails(tripId);
  }
  if (!context.mounted) return;
  // Paid since the list was loaded: nothing left to track or pay.
  final paid = details != null && ShipmentOrder.fromJson(details).isPaid;
  AppNavigator.pushRoute(
    context,
    MaterialPageRoute(
      builder: (_) => order.isUpcoming
          // A scheduled booking before its slot is a booking screen (slot,
          // driver, Change slot / Cancel); live tracking starts with the trip.
          ? OrderDetailsScreen(
              orderLabel: order.id,
              statusLabel: 'upcoming_status_scheduled'.tr(),
              tripId: order.tripId,
              loadId: order.tripId == null ? order.loadId : null,
              order: order,
            )
          : paid || order.status != OrderStatus.inTransit
          ? CompletedTripDetailsScreen(order: order, details: details)
          : LiveTrackingScreen(order: order),
    ),
  );
}

/// Track Order on a booking that was still searching when the list loaded:
/// back to its search, or to the trip when a driver accepted meanwhile.
Future<void> _openSearch(BuildContext context, ShipmentOrder order) async {
  final orders = context.read<OrdersProvider>();
  final booking = context.read<FindingDriverProvider>();
  // The app may have been closed, or the acceptance missed: ask again.
  await orders.loadOrders(refresh: true);
  if (!context.mounted) return;
  final search = orders.openSearch;
  if (search == null) {
    final trip = orders.tripForLoad(order.loadId ?? '');
    if (trip != null) return openShipmentOrder(context, trip);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('order_search_ended'.tr())));
    return;
  }
  booking.resumeSearch(
    loadId: search.loadId,
    load: search.load,
    booking: search.booking,
  );
  await AppNavigator.pushRoute(
    context,
    MaterialPageRoute(builder: (_) => const FindingDriverScreen()),
  );
}
