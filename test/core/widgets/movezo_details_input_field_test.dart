import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/movezo_details_input_field.dart';

void main() {
  testWidgets('empty state shows placeholders; invalid phone shows inline '
      'error below the box that clears once fixed', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final phone = TextEditingController();
    final notes = TextEditingController();
    addTearDown(name.dispose);
    addTearDown(phone.dispose);
    addTearDown(notes.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: Column(
              children: [
                MovezoDetailsInputField(
                  icon: CommonImages.user,
                  label: 'Full Name',
                  hint: 'Receiver name',
                  controller: name,
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? "Enter the receiver's name"
                      : null,
                ),
                MovezoDetailsInputField(
                  key: const ValueKey('phone'),
                  icon: CommonImages.phone,
                  label: 'Phone Number',
                  hint: '10-digit mobile number',
                  controller: phone,
                  isPhone: true,
                  validator: (v) => RegExp(r'^\d{10}$').hasMatch(v ?? '')
                      ? null
                      : 'Enter a valid 10-digit number',
                ),
                MovezoDetailsInputField(
                  icon: CommonImages.chat_Square,
                  label: 'Instructions (optional)',
                  hint: 'Any instructions for the crew',
                  controller: notes,
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Empty state: captions and placeholders, no errors.
    expect(find.text('Receiver name'), findsOneWidget);
    expect(find.text('10-digit mobile number'), findsOneWidget);
    expect(find.text('Any instructions for the crew'), findsOneWidget);
    expect(find.text('Enter a valid 10-digit number'), findsNothing);

    await tester.enterText(find.byType(TextField).at(0), 'Asha');
    await tester.enterText(find.byType(TextField).at(1), '98765');
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();

    final error = find.text('Enter a valid 10-digit number');
    expect(error, findsOneWidget);
    expect(find.text("Enter the receiver's name"), findsNothing);
    // The message sits below the phone box, not inside it.
    final phoneBox = find.descendant(
      of: find.byKey(const ValueKey('phone')),
      matching: find.byType(AnimatedContainer),
    );
    expect(
      tester.getTopLeft(error).dy,
      greaterThan(tester.getBottomLeft(phoneBox).dy),
    );
    final border =
        (tester.widget<AnimatedContainer>(phoneBox).decoration!
                    as BoxDecoration)
                .border!
            as Border;
    expect(border.top.color, movezoFieldErrorColor);

    // Re-validates while typing: fixing the number clears the error.
    await tester.enterText(find.byType(TextField).at(1), '9876543210');
    await tester.pump();
    expect(error, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
