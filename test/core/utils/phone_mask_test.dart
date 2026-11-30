import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/utils/phone_mask.dart';

void main() {
  test('only the last four digits of the mobile number are shown', () {
    expect(maskPhone('+919876543210'), '+91 ******3210');
    expect(maskPhone('9876543210'), '******3210');
    expect(maskPhone(null), isEmpty);
    expect(maskPhone('3210'), isEmpty);
  });
}
