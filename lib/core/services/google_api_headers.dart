import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'google_places_service.dart';

class GoogleApiHeaders {
  GoogleApiHeaders._();

  static const _channel = MethodChannel('movezo/app_identity');
  static Future<Map<String, String>>? _androidIdentity;

  static bool get _isIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// API key plus platform identity headers for a Google REST request.
  static Future<Map<String, String>> forRequest() async {
    if (_isIos) {
      return const {
        'X-Goog-Api-Key': GooglePlacesService.iosApiKey,
        'X-Ios-Bundle-Identifier': GooglePlacesService.iosBundleIdentifier,
      };
    }
    final headers = <String, String>{
      'X-Goog-Api-Key': GooglePlacesService.apiKey,
    };
    if (_isAndroid) headers.addAll(await _loadAndroidIdentity());
    return headers;
  }

  static Future<Map<String, String>> _loadAndroidIdentity() =>
      _androidIdentity ??= _channel
          .invokeMapMethod<String, String>('androidIdentity')
          .then(
            (identity) => {
              if (identity?['package']?.isNotEmpty == true)
                'X-Android-Package': identity!['package']!,
              if (identity?['sha1']?.isNotEmpty == true)
                'X-Android-Cert': identity!['sha1']!,
            },
          )
          .catchError((Object error) {
            // Retry on the next request instead of caching the failure.
            _androidIdentity = null;
            debugPrint('Google API Android identity unavailable: $error');
            return const <String, String>{};
          });
}
