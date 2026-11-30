import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('home and office shifting keep feature widgets separate', () {
    final homeFiles = Directory('lib/features/home_shifting')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    final officeFiles = Directory('lib/features/office_shifting')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));

    for (final file in homeFiles) {
      final source = file.readAsStringSync();
      expect(
        source,
        isNot(contains('office_shifting/')),
        reason: '${file.path} depends on Office Shifting',
      );
    }
    for (final file in officeFiles) {
      final source = file.readAsStringSync();
      expect(
        source,
        isNot(contains('home_shifting/')),
        reason: '${file.path} depends on Home Shifting',
      );
    }
  });
}
