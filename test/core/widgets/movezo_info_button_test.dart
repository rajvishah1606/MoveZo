import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/movezo_info_button.dart';

void main() {
  testWidgets('tapping (i) opens the popup and Got it closes it', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: MovezoInfoButton(info: MovezoInfo.weight)),
        ),
      ),
    );

    // Without loaded translations `.tr()` returns the key itself.
    expect(find.text('info_weight_title'), findsNothing);
    await tester.tap(find.byType(MovezoInfoButton));
    await tester.pumpAndSettle();
    expect(find.text('info_weight_title'), findsOneWidget);
    expect(find.text('info_weight_body'), findsOneWidget);

    await tester.tap(find.text('info_got_it'));
    await tester.pumpAndSettle();
    expect(find.text('info_weight_title'), findsNothing);
  });

  testWidgets('the small icon still has a comfortable tap area', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: MovezoInfoButton(info: MovezoInfo.fragile)),
        ),
      ),
    );
    final center = tester.getCenter(find.byType(MovezoInfoButton));
    // 12 px off-centre is outside the 10 px icon but inside the 32 px target.
    await tester.tapAt(center + const Offset(12, 0));
    await tester.pumpAndSettle();
    expect(find.text('info_fragile_title'), findsOneWidget);
  });

  testWidgets('body renders bullets and → rows from the sheet copy', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: InfoBody(
            text:
                'Pick the total weight.\n'
                '• It decides the vehicles.\n'
                '\n'
                'Up to 20 kg → 2 Wheeler',
          ),
        ),
      ),
    );

    expect(find.text('Pick the total weight.'), findsOneWidget);
    expect(find.text('It decides the vehicles.'), findsOneWidget);
    expect(find.text('Up to 20 kg'), findsOneWidget);
    expect(find.text('2 Wheeler'), findsOneWidget);
  });
}
