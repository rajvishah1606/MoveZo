import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/common_app_bar.dart';
import 'package:movezo/core/constants/layout_constants.dart';
import 'package:movezo/features/office_shifting/widgets/office_flow_widgets.dart';

void main() {
  testWidgets('keeps square back and action controls at the page edges', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var actionTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: CommonAppBar(
            titleWidget: const Text('Screen title'),
            // actionIcon: Icons.more_horiz,
            onActionTap: () => actionTapped = true,
          ),
        ),
      ),
    );

    final buttons = find.byType(CommonAppBarButton);
    expect(buttons, findsNWidgets(2));
    expect(tester.getSize(buttons.first), const Size.square(34));
    expect(tester.getSize(buttons.last), const Size.square(34));
    expect(
      tester.getTopLeft(buttons.first).dx,
      MovezoLayout.pageHorizontalPadding,
    );
    expect(
      tester.getBottomRight(buttons.last).dx,
      402 - MovezoLayout.pageHorizontalPadding,
    );

    await tester.tap(buttons.last);
    expect(actionTapped, isTrue);
  });

  testWidgets('keeps a centered title when there is no action', (tester) async {
    await tester.binding.setSurfaceSize(const Size(402, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          appBar: CommonAppBar(titleWidget: Text('Centered title')),
        ),
      ),
    );

    expect(tester.getCenter(find.text('Centered title')).dx, 201);
    expect(find.byType(CommonAppBarButton), findsOneWidget);
  });

  testWidgets('keeps shared fixed CTAs on the 25px page gutter', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: OfficePrimaryButton(
            label: 'Continue',
            onPressed: () {},
          ),
        ),
      ),
    );

    final buttonSurface = find.byType(Ink);
    expect(tester.getTopLeft(buttonSurface).dx, 25);
    expect(tester.getBottomRight(buttonSurface).dx, 402 - 25);
  });
}
