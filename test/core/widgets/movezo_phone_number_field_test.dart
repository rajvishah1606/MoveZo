import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/movezo_phone_number_field.dart';

void main() {
  testWidgets('centers hint and entered number with the country code', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: MovezoPhoneNumberField(
              controller: controller,
              hintText: 'Phone Number',
            ),
          ),
        ),
      ),
    );
    final countryCodeCenter = tester.getCenter(find.text('+91'));
    final hintCenter = tester.getCenter(find.text('Phone Number'));
    expect((countryCodeCenter.dy - hintCenter.dy).abs(), lessThan(1));

    await tester.enterText(find.byType(TextFormField), '9876543210');
    await tester.pump();

    final editableCenter = tester.getCenter(find.byType(EditableText));
    expect((countryCodeCenter.dy - editableCenter.dy).abs(), lessThan(1));

    final textField = tester.widget<TextField>(find.byType(TextField));
    expect(textField.textAlignVertical, TextAlignVertical.center);
    expect(textField.decoration?.isCollapsed, isTrue);
    expect(controller.text, '9876543210');
  });
}
