import 'dart:convert';

import 'package:flutter/foundation.dart';

class AppLogger {
  AppLogger._();

  static const int _chunkSize = 800;
  static final RegExp _sensitiveKey = RegExp(
    r'(authorization|access.?token|refresh.?token|password|otp)',
    caseSensitive: false,
  );

  static void debug(Object? message) {
    if (!kDebugMode) return;
    _write(message?.toString() ?? 'null');
  }

  static void apiRequest({
    required String method,
    required Uri uri,
    Map<String, String>? headers,
    String? body,
  }) {
    if (!kDebugMode) return;
    debug('================ [API REQUEST] ================');
    debug('Method : $method');
    debug('Full URL: $uri');
    if (headers != null) pretty('Headers', headers);
    if (body != null && body.isNotEmpty) pretty('Body', body);
    debug('================================================');
  }

  static void apiResponse({required int statusCode, required String body}) {
    if (!kDebugMode) return;
    debug('================ [API RESPONSE] ================');
    debug('Status Code : $statusCode');
    debug('Body :');
    _writeCopyableJson(_compact(body));
    debug('================================================');
  }

  static String _compact(String body) {
    if (body.isEmpty) return '{}';
    try {
      return jsonEncode(_redact(jsonDecode(body)));
    } catch (_) {
      return body.replaceAll(RegExp(r'[\r\n]+'), ' ');
    }
  }

  static void _writeCopyableJson(String json) {
    if (json.length <= _chunkSize) {
      debugPrintSynchronously(json, wrapWidth: null);
      return;
    }

    final safeBreaks = <int>[];
    var insideString = false;
    var escaped = false;
    for (var index = 0; index < json.length; index++) {
      final character = json.codeUnitAt(index);
      if (insideString) {
        if (escaped) {
          escaped = false;
        } else if (character == 0x5c) {
          escaped = true;
        } else if (character == 0x22) {
          insideString = false;
        }
      } else if (character == 0x22) {
        insideString = true;
      } else if (character == 0x2c) {
        safeBreaks.add(index + 1);
      }
    }

    var start = 0;
    while (start < json.length) {
      final target = (start + _chunkSize).clamp(0, json.length);
      final end = safeBreaks.lastWhere(
        (position) => position > start && position <= target,
        // A long JSON string may not contain a safe comma before the console
        // limit. Split it at the hard limit so no part of the response can be
        // truncated by Android Studio or Logcat.
        orElse: () => target,
      );
      debugPrintSynchronously(json.substring(start, end), wrapWidth: null);
      start = end;
    }
  }

  static void pretty(String label, Object? value) {
    if (!kDebugMode) return;
    Object? decoded = value;
    if (value is String) {
      try {
        decoded = jsonDecode(value);
      } catch (_) {
        decoded = value;
      }
    }
    final safe = _redact(decoded);
    final formatted = safe is String
        ? safe
        : const JsonEncoder.withIndent('  ').convert(safe);
    _write('$label : $formatted');
  }

  static Object? _redact(Object? value) {
    if (value is Map) {
      return value.map((key, item) {
        final name = key.toString();
        return MapEntry(
          name,
          _sensitiveKey.hasMatch(name) ? '<redacted>' : _redact(item),
        );
      });
    }
    if (value is List) return value.map(_redact).toList();
    return value;
  }

  static void _write(String message) {
    for (final line in message.split('\n')) {
      if (line.isEmpty) {
        debugPrintSynchronously('');
        continue;
      }
      for (var start = 0; start < line.length; start += _chunkSize) {
        final end = (start + _chunkSize).clamp(0, line.length);
        debugPrintSynchronously(line.substring(start, end));
      }
    }
  }
}
