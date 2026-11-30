import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/api_endpoints.dart';
import '../../utils/app_logger.dart';
import '../api_service.dart';
import '../shared_preferences.dart';
import 'status_notifier.dart';

/// Where the Firebase Cloud Messaging token comes from.
abstract class PushTokenSource {
  /// The current FCM token, or null when push is unavailable (not set up or
  /// no token yet).
  Future<String?> token();

  /// Emits whenever Firebase rotates the token.
  Stream<String> get tokenRefreshes;

  /// Discards the token, so messages sent to it no longer arrive.
  Future<void> delete();
}

/// Used where Firebase is not available (web, desktop, tests, or a failed
/// start): there is no token, so nothing is registered.
class UnavailablePushTokenSource implements PushTokenSource {
  const UnavailablePushTokenSource();

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokenRefreshes => const Stream.empty();

  @override
  Future<void> delete() async {}
}

/// Registers this phone for push notifications with
/// `POST /api/v2/config/devices` for the signed-in customer. Call [register]
/// after login and on every app start; a failure never blocks the user.
class PushRegistrationService {
  PushRegistrationService({
    PushTokenSource source = const UnavailablePushTokenSource(),
    ApiService? apiService,
  }) : _source = source,
       _apiService = apiService ?? ApiService();

  /// The app-wide instance. Replace it at startup with one that has a real
  /// [PushTokenSource].
  static PushRegistrationService instance = PushRegistrationService();

  /// Matches `version` in `pubspec.yaml`.
  static const appVersion = '1.0.0';

  static const _deviceIdKey = 'push_installation_id';

  final PushTokenSource _source;
  final ApiService _apiService;
  StreamSubscription<String>? _refreshes;
  Future<void>? _unregistering;

  /// Requests still running, by session and token.
  final _sending = <(String, String), Future<bool>>{};

  /// True when the server accepted the token.
  Future<bool> register() async {
    _refreshes ??= _source.tokenRefreshes.listen(
      (token) => unawaited(_send(token)),
      onError: (Object _) {},
    );
    try {
      // A token still being discarded must not be registered again.
      await _unregistering;
      final token = await _source.token();
      if (token == null || token.isEmpty) return false;
      return _send(token);
    } catch (error) {
      AppLogger.pretty('Push registration failed', '$error');
      return false;
    }
  }

  /// Call on sign-out: discards this phone's token so the signed-out
  /// customer's notifications stop arriving. The next sign-in gets a new one.
  Future<void> unregister() => _unregistering = _discardToken();

  Future<void> _discardToken() async {
    unawaited(StatusNotifier.instance.clear());
    try {
      await _source.delete();
    } catch (error) {
      AppLogger.pretty('Push token removal failed', '$error');
    }
  }

  Future<bool> _send(String token) async {
    try {
      final session = await AppPreferences.getAccessToken();
      if (session == null || session.isEmpty) return false;
      // [register] and the token stream can report the same token together.
      // The server fails the second of two simultaneous requests, so both
      // callers share one.
      final key = (session, token);
      return await (_sending[key] ??= _post(token).whenComplete(() {
        _sending.remove(key);
      }));
    } catch (error) {
      AppLogger.pretty('Push registration failed', '$error');
      return false;
    }
  }

  Future<bool> _post(String token) async {
    try {
      await _apiService.post(ApiEndpoints.registerDevice, {
        'token': token,
        'platform': platformName,
        'appVersion': appVersion,
        'deviceId': await _installationId(),
      }, requiresAuth: true);
      return true;
    } catch (error) {
      AppLogger.pretty('Push registration failed', '$error');
      return false;
    }
  }

  static String get platformName {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  /// A random id kept for this installation.
  Future<String> _installationId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceIdKey);
    if (existing != null) return existing;
    final random = Random.secure();
    final id = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await prefs.setString(_deviceIdKey, id);
    return id;
  }
}
