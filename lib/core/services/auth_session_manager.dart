import 'package:movezo/core/widgets/movezo_confirm_dialog.dart';
import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../routes/app_navigator.dart';
import '../widgets/session_scope.dart';
import 'push/push_registration_service.dart';
import 'shared_preferences.dart';

class AuthSessionManager {
  const AuthSessionManager._();

  static bool _isHandlingUnauthorized = false;

  /// The account signed in on another device (`auth:session_replaced`): the
  /// same clean-up as an expired session, with its own message. No token
  /// refresh is tried.
  static Future<void> handleSessionReplaced() => handleUnauthorized(
    titleKey: 'session_replaced_title',
    messageKey: 'session_replaced_message',
  );

  static Future<void> handleUnauthorized({
    String titleKey = 'session_expired_title',
    String messageKey = 'please_login_again',
  }) async {
    if (_isHandlingUnauthorized) return;
    _isHandlingUnauthorized = true;
    try {
      await AppPreferences.clearSession();
      unawaited(PushRegistrationService.instance.unregister());

      final context = AppNavigator.navigatorKey.currentContext;
      if (context == null || !context.mounted) return;

      await showMovezoConfirmDialog(
        context,
        title: titleKey.tr(),
        message: messageKey.tr(),
        confirmLabel: 'ok'.tr(),
        confirmKey: const ValueKey('session-expired-ok'),
      );

      final sessionContext = AppNavigator.navigatorKey.currentContext;
      if (sessionContext != null && sessionContext.mounted) {
        SessionScope.endSessionOf(sessionContext)();
      }
    } finally {
      _isHandlingUnauthorized = false;
    }
  }
}
