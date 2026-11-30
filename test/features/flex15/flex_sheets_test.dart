import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/flex15/widgets/flex_sheets.dart';

void main() {
  testWidgets('Agree & book stays disabled until the box is ticked', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                result = await showFlexRulesSheet(context, payNowPaise: 8300),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Untouched: tapping the button does nothing.
    await tester.tap(find.byKey(const ValueKey('flex-rules-accept')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('flex-rules-accept')), findsOneWidget);
    expect(result, isNull);
    expect(find.text('flex_tick_to_continue'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('flex-agree-checkbox')));
    await tester.pumpAndSettle();
    expect(find.text('flex_tick_to_continue'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('flex-rules-accept')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  test('flexRupees shows whole rupees without decimals', () {
    expect(flexRupees(8300), '₹83');
    expect(flexRupees(8350), '₹83.50');
  });
}
