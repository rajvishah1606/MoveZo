import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../routes/app_navigator.dart';
import '../../../routes/app_pages.dart';
import '../../order/provider/orders_provider.dart';
import '../provider/dashboard_provider.dart';

/// Navigation actions that target a specific page inside [DashboardScreen].
class DashboardNavigation {
  const DashboardNavigation._();

  /// Leaves the current feature flow and shows the dashboard's Home tab.
  ///
  /// Home's Active Orders and My Orders are reloaded on the way, so a trip
  /// that has just finished (Skip after the ePOD or rating) is no longer
  /// shown as active.
  static void returnToHome(BuildContext context) {
    // Looked up first: the context may be gone once the route is popped.
    final orders = context.read<OrdersProvider?>();
    context.read<DashboardProvider>().updateIndex(0);
    if (orders != null) unawaited(orders.loadOrders(refresh: true));

    final currentRoute = ModalRoute.of(context);
    if (currentRoute?.isFirst ?? true) {
      AppNavigator.pushReplacement(context, Routes.dashboard);
      return;
    }

    AppNavigator.popToFirst(context);
  }
}
