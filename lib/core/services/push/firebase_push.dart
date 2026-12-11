import 'dart:async';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../utils/app_logger.dart';
import 'local_notifications.dart';
import 'notification_target.dart';
import 'notification_tap_router.dart';
import 'push_registration_service.dart';
import 'status_notifier.dart';
import 'status_update.dart';

/// This phone's Firebase Cloud Messaging token.
class FirebasePushTokenSource implements PushTokenSource {
  FirebasePushTokenSource([FirebaseMessaging? messaging])
    : _messaging = messaging ?? FirebaseMessaging.instance;

  /// iOS gets its APNs token shortly after launch, and Firebase cannot issue
  /// a token before it.
  static const _apnsAttempts = 5;
  static const _apnsRetryDelay = Duration(seconds: 1);

  final FirebaseMessaging _messaging;

  @override
  Future<String?> token() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      for (
        var attempt = 1;
        await _messaging.getAPNSToken() == null;
        attempt++
      ) {
        if (attempt == _apnsAttempts) return null;
        await Future<void>.delayed(_apnsRetryDelay);
      }
    }
    return _messaging.getToken();
  }

  @override
  Stream<String> get tokenRefreshes => _messaging.onTokenRefresh;

  @override
  Future<void> delete() => _messaging.deleteToken();
}

/// A message that arrived while the app was in the background or closed. The
/// phone shows messages that carry a `notification` block by itself; a
/// data-only message is shown here, with its delivery progress. On iOS both
/// move the Live Activity along (a message with an alert reaches this code only
/// when it also sets `content-available`).
///
/// Android runs this in a separate isolate, so it builds its own notifier.
@pragma('vm:entry-point')
Future<void> handleBackgroundPush(RemoteMessage message) async {
  final shownBySystem = message.notification != null;
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  var notifier = StatusNotifier.instance;
  if (notifier.display == null) {
    notifier = StatusNotifier.instance = StatusNotifier(
      display: LocalNotifications(),
    );
  }
  if (shownBySystem && defaultTargetPlatform != TargetPlatform.iOS) {
    // Android shows the message itself; only the search status is left to
    // take down.
    final update = StatusUpdate.fromPush(message.data);
    if (update != null) await notifier.endSearchFor(update);
    return;
  }
  await notifier.pushMessage(
    message.data,
    title: message.notification?.title,
    body: message.notification?.body,
    messageId: message.messageId,
    shownBySystem: shownBySystem,
  );
}

/// Connects to Firebase (configured by `google-services.json` and
/// `GoogleService-Info.plist`), turns push registration on and handles
/// incoming messages. Android and iOS only; a failure leaves push off and the
/// app running.
Future<void> initializeFirebasePush() async {
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    return;
  }
  try {
    await Firebase.initializeApp();
    PushRegistrationService.instance = PushRegistrationService(
      source: FirebasePushTokenSource(),
    );
    final notifications = LocalNotifications();
    StatusNotifier.instance = StatusNotifier(display: notifications);
    FirebaseMessaging.onBackgroundMessage(handleBackgroundPush);
    // iOS hides alerts while the app is open unless asked to show them.
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
    // Not awaited: start-up must not wait for a notification.
    unawaited(_handleMessages(FirebaseMessaging.instance, notifications));
  } catch (error) {
    AppLogger.pretty('Firebase push unavailable', '$error');
  }
}

/// Sends every notification tap to My Notifications, and handles the messages
/// that arrive while the app is open.
Future<void> _handleMessages(
  FirebaseMessaging messaging,
  LocalNotifications notifications,
) async {
  void openTarget(NotificationTarget target) =>
      unawaited(NotificationTapRouter.instance.open(target));

  // Tapped while the app was in the background (on iOS, also while open):
  // goes to the screen the message is about (its trip, ticket, ...).
  FirebaseMessaging.onMessageOpenedApp.listen(
    (message) => openTarget(NotificationTarget.fromData(message.data)),
  );
  try {
    // A local notification or in-app banner carries its subject (`trip-12`).
    await notifications.start(
      onTap: (payload) => openTarget(NotificationTarget.fromSubject(payload)),
    );
    // iOS shows a message with a `notification` block itself; Android shows
    // nothing while the app is open.
    FirebaseMessaging.onMessage.listen(
      (message) => unawaited(
        StatusNotifier.instance.pushMessage(
          message.data,
          title: message.notification?.title,
          body: message.notification?.body,
          messageId: message.messageId,
          shownBySystem:
              defaultTargetPlatform == TargetPlatform.iOS &&
              message.notification != null,
        ),
      ),
    );
    // Tapped while the app was closed.
    final initial = await messaging.getInitialMessage();
    if (initial != null) {
      openTarget(NotificationTarget.fromData(initial.data));
    }
  } catch (error) {
    AppLogger.pretty('Notification handling unavailable', '$error');
  }
}
