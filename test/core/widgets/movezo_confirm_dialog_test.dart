import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/color_constant.dart';
import 'package:movezo/core/widgets/movezo_confirm_dialog.dart';

void main() {
  Future<Future<bool>> open(WidgetTester tester) async {
    late Future<bool> result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => result = showMovezoConfirmDialog(
              context,
              title: 'Cancel shipment?',
              message: 'Your driver will be released.',
              cancelLabel: 'Keep booking',
              confirmLabel: 'Yes, cancel',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('uses the standard pattern and returns true on confirm', (
    tester,
  ) async {
    final result = await open(tester);

    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.backgroundColor, colorWhite);
    final confirm = tester.widget<Text>(find.text('Yes, cancel'));
    expect(confirm.style?.color, colorsecondary);
    final cancel = tester.widget<Text>(find.text('Keep booking'));
    expect(cancel.style?.color, Colors.grey);
    expect(find.byType(Divider), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('movezo-confirm-ok')));
    await tester.pumpAndSettle();
    expect(await result, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('returns false on cancel and ignores barrier taps', (
    tester,
  ) async {
    final result = await open(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('movezo-confirm-cancel')));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
  });
}
