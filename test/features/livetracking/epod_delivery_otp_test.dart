import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/livetracking/model/epod_bundle.dart';

void main() {
  EpodBundle parse(Map<String, dynamic> epod) => EpodBundle.fromResponse({
    'data': {'epod': epod},
  });

  test('the Delivery OTP is only the code, whatever shape it arrives in', () {
    expect(parse({'deliveryOtp': '12345'}).deliveryOtp, '12345');
    expect(parse({'deliveryOtp': 12345}).deliveryOtp, '12345');
    expect(parse({'receiverOtp': '23456'}).deliveryOtp, '23456');
    expect(parse({'dropOtp': '34567'}).deliveryOtp, '34567');
    expect(
      parse({
        'otp': {'pickup': '11111', 'delivery': '22222'},
      }).deliveryOtp,
      '22222',
    );
    final detailed = parse({
      'deliveryOtp': {
        'code': '45678',
        'key': 'otp/45678.json',
        'verifiedAt': '2026-11-26T10:00:00Z',
      },
    });
    expect(detailed.deliveryOtp, '45678');
    expect(detailed.otpVerified, isTrue);
  });

  test('other details are never shown as the OTP', () {
    for (final value in <dynamic>[
      {'verified': true, 'key': 'otp/record'},
      {'pickup': '11111'},
      'Verified on 2026-11-26',
      '*****',
      true,
    ]) {
      expect(
        parse({'deliveryOtp': value}).deliveryOtp,
        isNull,
        reason: '$value',
      );
    }
  });
}
