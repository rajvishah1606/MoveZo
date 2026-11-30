import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'English, Hindi, and Gujarati catalogs have matching non-empty keys',
    () {
      final catalogs = <String, Map<String, dynamic>>{
        for (final locale in const ['en', 'hi', 'gu'])
          locale:
              jsonDecode(
                    File('assets/translations/$locale.json').readAsStringSync(),
                  )
                  as Map<String, dynamic>,
      };

      final expectedKeys = catalogs['en']!.keys.toSet();
      for (final entry in catalogs.entries) {
        expect(
          entry.value.keys.toSet(),
          expectedKeys,
          reason: '${entry.key} must contain the same keys as English',
        );
        for (final value in entry.value.values) {
          expect(value, isA<String>());
          expect((value as String).trim(), isNotEmpty);
        }
      }
    },
  );
}
