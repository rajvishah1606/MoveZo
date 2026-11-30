import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/inline_field_validation.dart';

void main() {
  testWidgets('error sits below fixed input and clears while typing', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InlineFieldValidation(
            enabled: true,
            listenable: controller,
            validator: () => controller.text.isEmpty ? 'Required' : null,
            child: SizedBox(
              height: 56,
              child: TextField(controller: controller),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.text('Required')).dy,
      greaterThanOrEqualTo(56),
    );
    await tester.enterText(find.byType(TextField), 'Valid');
    await tester.pump();
    expect(find.text('Required'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
