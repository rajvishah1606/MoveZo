import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/color_constant.dart';
import 'package:movezo/core/widgets/app_system_safe_area.dart';

void main() {
  for (final bottom in [24.0, 34.0]) {
    testWidgets('reserves system insets once with bottom $bottom', (
      tester,
    ) async {
      const content = Key('content');
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              padding: EdgeInsets.only(top: 44, bottom: bottom),
              viewPadding: EdgeInsets.only(top: 44, bottom: bottom),
            ),
            child: const AppSystemSafeArea(
              child: SafeArea(child: SizedBox.expand(key: content)),
            ),
          ),
        ),
      );
      final rect = tester.getRect(find.byKey(content));
      expect(rect.top, 44);
      expect(rect.bottom, 600 - bottom);
      expect(
        MediaQuery.paddingOf(tester.element(find.byKey(content))),
        EdgeInsets.zero,
      );
    });
  }

  testWidgets('paints both system inset bands with the Figma background', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: AppSystemSafeArea(child: SizedBox.expand())),
    );

    final surface = tester.widget<ColoredBox>(find.byType(ColoredBox).last);
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
    );

    expect(surface.color, colorbackground);
    expect(region.value.systemNavigationBarColor, colorbackground);
    expect(region.value.statusBarColor, Colors.transparent);
  });
}
