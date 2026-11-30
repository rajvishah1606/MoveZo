import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/utlis/input_validators.dart';

void main() {
  test('Indian mobile numbers must be 10 digits starting with 6-9', () {
    for (final ok in ['9876543210', '8866937834', '7000000000', '6123456789']) {
      expect(InputValidators.mobileNumber(ok), isNull, reason: ok);
    }
    for (final bad in [
      '1234567890',
      '0123456789',
      '5555555555',
      '12345',
      '98765432',
      '98765432101',
      '98765 43210',
      '',
    ]) {
      expect(InputValidators.mobileNumber(bad), isNotNull, reason: bad);
      expect(InputValidators.isValidIndianMobile(bad), isFalse, reason: bad);
    }
  });
}
