import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/otp/provider/otp_provider.dart';

void main() {
  testWidgets('enables OTP resend only after 30 seconds', (tester) async {
    final provider = OtpProvider();
    addTearDown(provider.dispose);

    provider.startResendCountdown();
    expect(provider.resendSeconds, 30);
    expect(provider.canResend, isFalse);

    await tester.pump(const Duration(seconds: 29));
    expect(provider.resendSeconds, 1);
    expect(provider.canResend, isFalse);

    await tester.pump(const Duration(seconds: 1));
    expect(provider.resendSeconds, 0);
    expect(provider.canResend, isTrue);
    expect(provider.resendTimerLabel, '00:00');
  });
}
