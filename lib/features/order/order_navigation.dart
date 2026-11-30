import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../routes/app_navigator.dart';
import '../livetracking/screens/live_tracking_screen.dart';
import 'provider/orders_provider.dart';
import 'screens/completed_trip_details_screen.dart';

/// Opens [order] the same way from My Orders and the Home Active Orders
/// section: delivered and cancelled trips show their details (no live
/// tracking), every other status opens live tracking. Trip details are fetched first when the order has a trip.
Future<void> openShipmentOrder(
  BuildContext context,
  ShipmentOrder order,
) async {
  final tripId = order.tripId;
  Map<String, dynamic>? details;
  if (tripId != null) {
    details = await context.read<OrdersProvider>().fetchTripDetails(tripId);
  }
  if (!context.mounted) return;
  AppNavigator.pushRoute(
    context,
    MaterialPageRoute(
      builder: (_) => order.status != OrderStatus.inTransit
          ? CompletedTripDetailsScreen(order: order, details: details)
          : LiveTrackingScreen(order: order),
    ),
  );
}
