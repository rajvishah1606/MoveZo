import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../routes/app_navigator.dart';
import '../../../routes/app_pages.dart';
import '../shared_preferences.dart';

/// Opens My Notifications when the customer taps a notification.
///
/// A tap that launches the app waits until the dashboard is showing, so the
/// start-up screens cannot replace the page it opens.
class NotificationTapRouter {
  /// The app-wide instance; tests replace it.
  static NotificationTapRouter instance = NotificationTapRouter();

  bool _pending = false;
  int _dashboards = 0;

  /// Call for every notification tap. Ignored when signed out.
  Future<void> open() async {
    final session = await AppPreferences.getAccessToken();
    if (session == null || session.isEmpty) return;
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
