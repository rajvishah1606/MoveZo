import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/main.dart';

void main() {
  test(
    'MoveZo keeps its light surface palette in both system theme branches',
    () {
      final light = buildMovezoTheme();
      final systemDarkBranch = buildMovezoTheme();

      expect(light.brightness, Brightness.light);
      expect(systemDarkBranch.brightness, Brightness.light);
      expect(
        systemDarkBranch.colorScheme.onSurface.computeLuminance(),
        lessThan(.5),
      );
      expect(systemDarkBranch.scaffoldBackgroundColor, const Color(0xFFF9F9F9));
    },
  );
}
