import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/otp/provider/otp_provider.dart';

void main() {
  test('typing, deleting and pasting fill the five boxes from one field', () {
    final provider = OtpProvider();
    addTearDown(provider.dispose);

    provider.onOtpInputChanged('12345');
    expect(provider.otpControllers.map((c) => c.text).join(), '12345');
    expect(provider.otpError, isNull);

    // Backspace after a wrong OTP: the last digit goes, then the one before.
    provider.onOtpInputChanged('1234');
    expect(provider.otpControllers[4].text, isEmpty);
    expect(provider.activeBox, 4);
    provider.onOtpInputChanged('123');
    provider.onOtpInputChanged('12');
    expect(provider.otpControllers.map((c) => c.text).join(), '12');
    expect(provider.activeBox, 2);

    // Paste with extra characters keeps only the first five digits.
    provider.onOtpInputChanged('9 8-7654321');
    expect(provider.otpControllers.map((c) => c.text).join(), '98765');

    provider.clearInputs();
    expect(provider.otpInput.text, isEmpty);
    expect(provider.otpControllers.every((c) => c.text.isEmpty), isTrue);
  });

  testWidgets('Backspace on the real field deletes digit by digit', (
    tester,
  ) async {
    final provider = OtpProvider();
    addTearDown(provider.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextField(
            controller: provider.otpInput,
            focusNode: provider.otpInputFocus,
            onChanged: provider.onOtpInputChanged,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '12345');
    expect(provider.otpControllers[4].text, '5');
    await tester.enterText(find.byType(TextField), '1234');
    await tester.enterText(find.byType(TextField), '123');
    expect(provider.otpControllers.map((c) => c.text).join(), '123');
  });
}
