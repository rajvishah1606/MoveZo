import 'package:permission_handler/permission_handler.dart';

import '../utils/app_logger.dart';

/// Whether the phone lets MoveZo show notifications.
enum NotificationAccess {
  allowed,

  /// Not allowed yet, and the system prompt can still be shown.
  denied,

  /// Only the phone's settings can change it.
  blocked,

  /// Could not be checked (unsupported platform).
  unknown,
}

/// The phone's notification permission (Android 13+ `POST_NOTIFICATIONS`,
/// iOS alert / badge / sound). A failure never blocks the user.
class NotificationPermissionService {
  const NotificationPermissionService();

  /// The app-wide instance; tests replace it.
  static NotificationPermissionService instance =
      const NotificationPermissionService();

  /// The current state, without showing any prompt.
  Future<NotificationAccess> status() =>
      _read(() => Permission.notification.status);

  /// Shows the system prompt if the phone still allows asking; otherwise
  /// returns the current state.
  Future<NotificationAccess> request() =>
      _read(() => Permission.notification.request());

  /// Opens MoveZo's page in the phone settings.
  Future<bool> openSettings() async {
    try {
      return await openAppSettings();
    } catch (error) {
      AppLogger.debug('Could not open app settings: $error');
      return false;
    }
  }

  Future<NotificationAccess> _read(
    Future<PermissionStatus> Function() lookUp,
  ) async {
    try {
      final status = await lookUp();
      if (status.isGranted || status.isProvisional) {
        return NotificationAccess.allowed;
      }
      return status.isPermanentlyDenied || status.isRestricted
          ? NotificationAccess.blocked
          : NotificationAccess.denied;
    } catch (error) {
      AppLogger.debug('Notification permission unavailable: $error');
      return NotificationAccess.unknown;
    }
  }
}
