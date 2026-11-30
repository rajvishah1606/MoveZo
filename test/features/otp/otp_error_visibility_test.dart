import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/otp/provider/otp_provider.dart';
import 'package:movezo/features/otp/screens/otp_screen.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Verify waits for every digit and shows no early error', (
    tester,
  ) async {
    final provider = OtpProvider();
    addTearDown(provider.dispose);
    final error = find.text('Please enter full 5-digit OTP');
    bool enabled() =>
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed !=
        null;

    Future<void> openScreen() async {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: const MaterialApp(home: OtpScreen()),
        ),
      );
      await tester.pump();
    }

    await openScreen();
    expect(enabled(), isFalse);
    provider.onOtpInputChanged('1234');
    await tester.pump();
    expect(enabled(), isFalse);
    provider.onOtpInputChanged('12345');
    await tester.pump();
    expect(enabled(), isTrue);
    expect(error, findsNothing);

    // Leave and come back: resending clears the boxes through the same call.
    await tester.pumpWidget(const SizedBox());
    provider.clearInputs();
    await openScreen();
    expect(enabled(), isFalse);
    expect(error, findsNothing);

    // Stops the resend countdown timer.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 31));
  });
}
