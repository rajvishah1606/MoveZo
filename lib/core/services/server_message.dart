import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';

/// [key] translated, or [english] when no translations are loaded.
String localizedOr(String key, String english) {
  final text = key.tr();
  return text == key ? english : text;
}

/// Text from a server error (API body or socket payload) that is safe to show
/// the customer, or null when it holds none. JSON, validation rule codes
/// (`VALIDATION_PINCODE_MATCHES`) and HTML are never returned.
///
/// The two rules with their own wording: a drop too close to the pickup, and
/// an invalid pincode.
String? readableServerMessage(Object? value) {
  if (_dropTooClose.hasMatch(_asText(value))) {
    return localizedOr(
      'v_drop_too_close',
      'Please select a drop-off location at least 1 km away to place your order.',
    );
  }
  return _readable(value, 0);
}

/// The server's wording of the minimum drop distance is undocumented, so the
/// likely codes and sentences are all matched.
final _dropTooClose = RegExp(
  r'at least 1 ?km'
  r'|distance_?km must not be less than'
  r'|distance_?km_?(min|too)'
  r'|min(imum)?[ _.]?((drop|trip|order)[ _.]?)?distance'
  r'|distance[ _.](is[ _.])?(too[ _.])?(short|small|low|close|below|min)'
  r'|(drop|drop_?off|location)s?[ _.](location[ _.])?(is[ _.])?too[ _.](close|near)',
  caseSensitive: false,
);

/// `VALIDATION_PINCODE_MATCHES`, `validation.PINCODE`, `UNAUTHORIZED`.
final _code = RegExp(r'^([A-Za-z0-9]+([_.][A-Za-z0-9]+)+\.?|[A-Z0-9]{4,})$');

/// Where servers put the sentence, most specific first.
const _messageKeys = [
  'validationErrors',
  'message',
  'msg',
  'constraints',
  'errors',
  'children',
  'details',
  'error',
  'detail',
  'description',
  'code',
];

/// Keys whose map is `{field or rule: message}`.
const _messageMaps = {'validationErrors', 'constraints', 'errors'};

String _asText(Object? value) {
  if (value is String) return value;
  try {
    return jsonEncode(value);
  } on JsonUnsupportedObjectError {
    return '$value';
  }
}

String? _readable(Object? value, int depth) {
  if (depth > 6) return null;
  if (value is List) {
    for (final item in value) {
      final text = _readable(item, depth + 1);
      if (text != null) return text;
    }
    return null;
  }
  if (value is Map) {
    for (final key in _messageKeys) {
      final nested = value[key];
      var text = _readable(nested, depth + 1);
      if (text == null && nested is Map && _messageMaps.contains(key)) {
        text = _readable(nested.values.toList(), depth + 1);
      }
      if (text != null) return text;
    }
    return null;
  }
  if (value is! String) return null;
  final text = value.trim();
  if (text.isEmpty || text.startsWith('<')) return null;
  if (text.startsWith('{') || text.startsWith('[')) {
    try {
      return _readable(jsonDecode(text), depth + 1);
    } on FormatException {
      return null;
    }
  }
  if (text.contains('{"') || text.contains('":')) return null;
  if (_code.hasMatch(text)) {
    return text.toUpperCase().contains('PINCODE')
        ? localizedOr('invalid_pincode', 'Enter a valid 6-digit pincode')
        : null;
  }
  return text;
}
