import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's translations for notifications.
///
/// A message that arrives while the app is in the background is handled where
/// there is no widget tree for `.tr()`, so the translation file is read
/// directly, in the language the customer chose.
class PushTexts {
  const PushTexts(this._values);

  final Map<String, dynamic> _values;

  static const _languages = ['en', 'hi', 'gu'];

  /// easy_localization keeps the chosen locale under this preference.
  static const _localeKey = 'locale';

  static Future<PushTexts> load([AssetBundle? bundle]) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_localeKey)?.split(RegExp('[_-]')).first;
    final device = PlatformDispatcher.instance.locale.languageCode;
    final language = [
      saved,
      device,
    ].firstWhere(_languages.contains, orElse: () => _languages.first)!;
    final json = await (bundle ?? rootBundle).loadString(
      'assets/translations/$language.json',
    );
    return PushTexts(jsonDecode(json) as Map<String, dynamic>);
  }

  /// The text for [key] with each `{}` replaced by the next of [args]; the key
  /// itself when there is no text.
  String text(String key, [List<String> args = const []]) {
    var value = _values[key]?.toString() ?? key;
    for (final arg in args) {
      value = value.replaceFirst('{}', arg);
    }
    return value;
  }
}
