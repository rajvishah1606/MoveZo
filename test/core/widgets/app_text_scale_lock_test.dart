import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/app_text_scale_lock.dart';

void main() {
  testWidgets(
    'locks text scaling and bold text without changing other MediaQuery values',
    (tester) async {
      const deviceSize = Size(390, 844);
      double? scaledFontSize;
      bool? boldText;
      Size? observedSize;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: deviceSize,
            textScaler: TextScaler.linear(2),
            boldText: true,
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: AppTextScaleLock(
              child: Builder(
                builder: (context) {
                  final mediaQuery = MediaQuery.of(context);
                  scaledFontSize = mediaQuery.textScaler.scale(16);
                  boldText = mediaQuery.boldText;
                  observedSize = mediaQuery.size;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      expect(scaledFontSize, 16);
      expect(boldText, isFalse);
      expect(observedSize, deviceSize);
    },
  );
}
