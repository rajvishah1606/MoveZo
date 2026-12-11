import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleState, Color, WidgetsBinding;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../widgets/delivery_progress_banner.dart';
import 'live_activity.dart';
import 'notification_card_image.dart';
import 'status_notifier.dart';

/// Shows the app's own notifications: status updates with delivery progress,
/// and the push messages the phone does not show by itself.
///
/// Android draws a progress bar in the notification. iOS cannot, so there a
/// delivery's progress is a [DeliveryProgressBanner] while the app is open and
/// a [LiveActivity] on the Lock Screen, in Notification Center and in the
/// Dynamic Island. Where neither can be shown, an ordinary notification writes
/// the progress as dots and a step number.
class LocalNotifications implements NotificationDisplay {
  LocalNotifications({
    FlutterLocalNotificationsPlugin? plugin,
    LiveActivity liveActivity = const LiveActivity(),
    DeliveryProgressBanner? banner,
    bool Function()? appIsOpen,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _liveActivity = liveActivity,
       _banner = banner ?? DeliveryProgressBanner(),
       _appIsOpen = appIsOpen ?? _isAppOpen;

  /// `AndroidManifest.xml` names the same id as Firebase's default channel,
  /// so alerts look alike whether or not the app is open.
  static const channel = AndroidNotificationChannel(
    'movezo_updates',
    'Booking and delivery updates',
    description: 'Updates about your bookings, deliveries and account.',
    importance: Importance.high,
  );

  /// `res/drawable/ic_notification.xml`.
  static const _icon = 'ic_notification';

  final FlutterLocalNotificationsPlugin _plugin;
  final LiveActivity _liveActivity;
  final DeliveryProgressBanner _banner;
  final bool Function() _appIsOpen;
  void Function(String? payload)? _onTap;
  Future<void>? _started;

  static bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

  static bool _isAppOpen() => !const {
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.detached,
  }.contains(WidgetsBinding.instance.lifecycleState);

  /// Creates the channel. [onTap] runs when the in-app banner or one of these
  /// notifications is tapped, including a tap that launched the app (on iOS
  /// only the banner: Firebase owns the notification delegate, so tapping a
  /// notification just opens the app).
  Future<void> start({void Function(String? payload)? onTap}) {
    _onTap ??= onTap;
    return _started ??= _start(onTap).catchError((Object error) {
      _started = null;
      throw error;
    });
  }

  Future<void> _start(void Function(String? payload)? onTap) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
        // The app asks for permission itself, on Home.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: onTap == null
          ? null
          : (response) => onTap(response.payload),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);
    if (onTap == null) return;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      onTap(launch?.notificationResponse?.payload);
    }
  }

  @override
  Future<void> show(PhoneNotification notification) async {
    final step = notification.step;
    if (notification.ongoing) return _showOngoing(notification);
    if (_isIOS) {
      if (await _showProgress(notification)) return;
      // iOS would alert again for a refresh, so it keeps the earlier text.
      if (notification.quiet) return;
    }
    await start();
    // iOS cannot start a Live Activity from the background, so a delivery
    // update that arrives with the screen off carries the delivery card as a
    // picture: the vehicle when collapsed, the whole card when expanded.
    final card = _isIOS && step != null
        ? await NotificationCardImage.render(notification)
        : null;
    await _plugin.show(
      id: notification.id,
      title: notification.title,
      body: notification.body,
      // The subject (`trip-12`) says which screen a tap opens.
      payload: notification.subject,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: _icon,
          color: const Color(0xFF272AB8),
          styleInformation: BigTextStyleInformation(notification.body),
          subText: notification.stepLabel,
          showProgress: step != null,
          maxProgress: notification.steps,
          progress: step ?? 0,
          onlyAlertOnce: notification.quiet,
        ),
        iOS: DarwinNotificationDetails(
          attachments: card == null
              ? null
              : [
                  DarwinNotificationAttachment(
                    card.path,
                    thumbnailClippingRect:
                        DarwinNotificationAttachmentThumbnailClippingRect(
                          x: card.thumbnail.x,
                          y: card.thumbnail.y,
                          width: card.thumbnail.width,
                          height: card.thumbnail.height,
                        ),
                  ),
                ],
          subtitle: step == null
              ? null
              : '${progressDots(step, notification.steps)}  '
                    '${notification.stepLabel}',
        ),
      ),
    );
  }

  /// How long Android keeps the search status if nothing ever ends it.
  static const _searchStatusLimit = Duration(minutes: 15);

  /// Android: a silent notification with a moving bar that stays in the shade.
  /// iOS: the Live Activity, which can only be started while the app is open;
  /// without one, a quiet ordinary notification once the app is left.
  Future<void> _showOngoing(PhoneNotification notification) async {
    if (_isIOS) {
      if (await _liveActivity.show(notification, alert: false)) return;
      if (_appIsOpen()) return;
    }
    await start();
    await _plugin.show(
      id: notification.id,
      title: notification.title,
      body: notification.body,
      payload: notification.subject,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          icon: _icon,
          color: const Color(0xFF272AB8),
          styleInformation: BigTextStyleInformation(notification.body),
          ongoing: true,
          autoCancel: false,
          silent: true,
          onlyAlertOnce: true,
          showProgress: true,
          indeterminate: true,
          timeoutAfter: _searchStatusLimit.inMilliseconds,
        ),
        iOS: const DarwinNotificationDetails(
          presentSound: false,
          interruptionLevel: InterruptionLevel.passive,
        ),
      ),
    );
  }

  @override
  Future<void> endProgress(PhoneNotification notification) async {
    if (_isIOS) await _liveActivity.end(notification);
  }

  /// Shows an iOS delivery update with its progress bar. False when an
  /// ordinary notification is still needed.
  Future<bool> _showProgress(PhoneNotification notification) async {
    if (notification.endsProgress) await _liveActivity.end(notification);
    if (notification.step == null) return false;
    final open = _appIsOpen();
    final live = await _liveActivity.show(
      notification,
      // The banner is the alert while the app is open.
      alert: !open && !notification.quiet,
    );
    if (!open) return live;
    if (notification.quiet) return true;
    return _banner.show(
      notification,
      onTap: () => _onTap?.call(notification.subject),
    );
  }

  @override
  Future<void> refresh(PhoneNotification notification) async {
    if (!_isIOS) return;
    if (notification.endsProgress) {
      await _liveActivity.end(notification);
    } else if (notification.step != null) {
      await _liveActivity.show(notification, alert: false);
    }
  }

  @override
  Future<void> stopProgress() async {
    if (!_isIOS) return;
    _banner.hide();
    await _liveActivity.endAll();
  }

  /// `●●○○○` for step 2 of 5.
  static String progressDots(int step, int steps) =>
      '●' * step + '○' * (steps - step);

  @override
  Future<void> cancel(int id) async {
    await start();
    await _plugin.cancel(id: id);
  }

  @override
  Future<void> cancelAll() async {
    await stopProgress();
    await start();
    await _plugin.cancelAll();
  }
}
