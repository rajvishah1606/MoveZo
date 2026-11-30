import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../routes/app_navigator.dart';
import '../../../routes/app_pages.dart';
import '../provider/dashboard_provider.dart';

/// Navigation actions that target a specific page inside [DashboardScreen].
class DashboardNavigation {
  const DashboardNavigation._();

  /// Leaves the current feature flow and shows the dashboard's Home tab.
  static void returnToHome(BuildContext context) {
    context.read<DashboardProvider>().updateIndex(0);

    final currentRoute = ModalRoute.of(context);
    if (currentRoute?.isFirst ?? true) {
      AppNavigator.pushReplacement(context, Routes.dashboard);
      return;
    }

    AppNavigator.popToFirst(context);
  }
}
