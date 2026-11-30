import 'dart:async';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/push/status_notifier.dart';
import '../../../core/services/shared_preferences.dart';

/// `PATCH /notifications/preferences`. The API has no GET, so the last value
/// the server confirmed is kept on the device to show the switch state.
class NotificationPreferencesApi {
  NotificationPreferencesApi({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  /// Push alerts (`channels.fcm`) as last saved on this device; on by default.
  static Future<bool> pushEnabled() =>
      AppPreferences.getPushNotificationsEnabled();

  /// `channels.fcm` from a preferences object such as `/auth/me`
  /// `notificationPreferences` (`{channels: {fcm}}`); null when absent.
  static bool? pushFrom(Object? preferences) {
    final channels = preferences is Map ? preferences['channels'] : null;
    final fcm = channels is Map ? channels['fcm'] : null;
    return fcm is bool ? fcm : null;
  }

  /// Turns push alerts on or off. Only `channels.fcm` is sent, so in-app
  /// notifications and the per-type settings keep their server values.
  /// Returns the value the server confirmed (the requested one when the
  /// reply omits it); throws when the call fails.
  Future<bool> setPushEnabled(bool enabled) async {
    final response = await _apiService.patch(
      ApiEndpoints.notificationPreferences,
      {
        'channels': {'fcm': enabled},
      },
      requiresAuth: true,
    );
    final data = response is Map ? response['data'] : null;
    final preferences = data is Map ? data['preferences'] : null;
    final channels = preferences is Map ? preferences['channels'] : null;
    final confirmed = channels is Map && channels['fcm'] is bool
        ? channels['fcm'] as bool
        : enabled;
    await AppPreferences.setPushNotificationsEnabled(confirmed);
    if (!confirmed) unawaited(StatusNotifier.instance.stopProgress());
    return confirmed;
  }
}
