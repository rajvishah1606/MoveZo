import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../features/dashboard/provider/dashboard_provider.dart';
import '../../../features/finding_driver/provider/finding_driver_provider.dart';
import '../../../features/finding_driver/screens/finding_driver_screen.dart';
import '../../../features/order/order_navigation.dart';
import '../../../features/order/provider/orders_provider.dart';
import '../../../features/support/screens/support_ticket_detail_screen.dart';
import '../../../routes/app_navigator.dart';
import '../../../routes/app_pages.dart';
import '../shared_preferences.dart';
import 'notification_target.dart';

/// Opens the screen a tapped notification is about: the trip (live tracking,
/// or its details once finished), a support ticket, or the search for a
/// driver. Anything else, or a screen that cannot be found, opens My
/// Notifications.
///
/// A tap that launches the app waits until the dashboard is showing, so the
/// start-up screens cannot replace the page it opens.
class NotificationTapRouter {
  /// The app-wide instance; tests replace it.
  static NotificationTapRouter instance = NotificationTapRouter();

  bool _pending = false;
  int _dashboards = 0;
  NotificationTarget _target = NotificationTarget.none;

  /// Call for every notification tap with what it is about. Ignored when
  /// signed out.
  Future<void> open([
    NotificationTarget target = NotificationTarget.none,
  ]) async {
    final session = await AppPreferences.getAccessToken();
    if (session == null || session.isEmpty) return;
    _target = target;
    _pending = true;
    _openWhenReady();
  }

  void dashboardShown() {
    _dashboards++;
    _openWhenReady();
  }

  void dashboardClosed() {
    _dashboards--;
    // Signed out: a waiting tap must not carry over to the next customer.
    if (_dashboards == 0) _pending = false;
  }

  void _openWhenReady() {
    if (!_pending || _dashboards == 0) return;
    // After the frame: the dashboard may still be building.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _openNow())
      ..ensureVisualUpdate();
  }

  void _openNow() {
    final navigator = AppNavigator.navigatorKey.currentState;
    if (!_pending || navigator == null) return;
    _pending = false;
    final target = _target;
    _target = NotificationTarget.none;
    if (target.kind == NotificationKind.none) {
      _openList(navigator);
    } else {
      unawaited(_openTarget(navigator, target));
    }
  }

  Future<void> _openTarget(
    NavigatorState navigator,
    NotificationTarget target,
  ) async {
    try {
      final context = navigator.context;
      switch (target.kind) {
        case NotificationKind.support:
          await AppNavigator.pushRoute(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  SupportTicketDetailScreen(ticketId: target.ticketId!),
            ),
          );
          return;
        case NotificationKind.trip:
          final order = await _findOrder(context, target.tripId!);
          if (order != null && navigator.mounted) {
            await openShipmentOrder(navigator.context, order);
            return;
          }
        case NotificationKind.tab:
          final dashboard = context.read<DashboardProvider>();
          // Closes whatever is on top (My Notifications, a tracking page)
          // and shows the tab.
          navigator.popUntil((route) => route.isFirst);
          dashboard.updateIndex(target.tab ?? 0);
          return;
        case NotificationKind.load:
          final booking = context.read<FindingDriverProvider?>();
          if (booking != null && booking.isSearching) {
            await AppNavigator.pushRoute(
              context,
              MaterialPageRoute(builder: (_) => const FindingDriverScreen()),
            );
            return;
          }
        case NotificationKind.none:
          break;
      }
    } catch (_) {
      // Falls through to the list.
    }
    if (navigator.mounted) _openList(navigator);
  }

  /// The customer's order for [tripId]: from what My Orders already holds,
  /// else after a refresh (waiting for one that is already running), else
  /// built from the trip's own details.
  Future<ShipmentOrder?> _findOrder(BuildContext context, int tripId) async {
    final orders = context.read<OrdersProvider>();
    ShipmentOrder? find() {
      final active = orders.activeOrder;
      if (active?.tripId == tripId) return active;
      return orders.history.where((o) => o.tripId == tripId).firstOrNull;
    }

    final known = find();
    if (known != null) return known;
    await orders.loadOrders(refresh: true);
    // A load already in flight returns at once: wait for it to finish.
    for (var i = 0; i < 40 && orders.isLoading; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final refreshed = find();
    if (refreshed != null) return refreshed;
    final details = await orders.fetchTripDetails(tripId);
    if (details == null) return null;
    return ShipmentOrder.fromJson({
      ...details,
      'tripId': details['tripId'] ?? details['id'] ?? tripId,
    }, isActive: true);
  }

  void _openList(NavigatorState navigator) {
    var alreadyOpen = false;
    // Stops at the first route, so nothing is popped; it only reads the top.
    navigator.popUntil((route) {
      alreadyOpen = route.settings.name == Routes.notifications;
      return true;
    });
    // Replacing an open list reloads it instead of stacking a second one.
    unawaited(
      alreadyOpen
          ? AppNavigator.pushReplacement(
              navigator.context,
              Routes.notifications,
            )
          : AppNavigator.push(navigator.context, Routes.notifications),
    );
  }
}
