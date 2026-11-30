import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/color_constant.dart';
import 'package:movezo/core/widgets/movezo_text_field.dart';

void main() {
  testWidgets('centers single-line text and applies shared placeholder color', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MovezoTextField(
            decoration: InputDecoration(hintText: 'Placeholder'),
          ),
        ),
      ),
    );

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.textAlignVertical, TextAlignVertical.center);
    expect(field.decoration?.hintStyle?.color, colorPlaceHolder);
  });

  testWidgets('keeps multiline text top-aligned', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MovezoTextField(maxLines: 4))),
    );

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.textAlignVertical, TextAlignVertical.top);
  });

  testWidgets('uses regular shared color for entered text', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MovezoTextField(
            style: TextStyle(
              color: Colors.red,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.style?.color, colorregulartext);
    expect(field.style?.fontWeight, FontWeight.w400);
    expect(field.style?.fontSize, 18);
  });

  testWidgets('allows a multiline field to opt into centered alignment', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MovezoTextField(
            maxLines: 2,
            textAlignVertical: TextAlignVertical.center,
          ),
        ),
      ),
    );

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.textAlignVertical, TextAlignVertical.center);
  });

  testWidgets('renders validator errors in the shared red error style', (
    tester,
  ) async {
    final formKey = GlobalKey<FormState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: MovezoTextField(
              validator: (value) =>
                  'Please enter a valid 10-digit phone number',
            ),
          ),
        ),
      ),
    );

    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    final error = tester.widget<Text>(
      find.text('Please enter a valid 10-digit phone number'),
    );
    expect(error.style?.color, ThemeData().colorScheme.error);
  });
}
