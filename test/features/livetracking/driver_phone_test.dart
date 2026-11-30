import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/livetracking/model/driver_phone.dart';

void main() {
  test('prefers the assigned driver map', () {
    expect(
      driverPhoneFrom({'phone': '+91 98765-43210'}, {'driverPhone': '111111'}),
      '+919876543210',
    );
  });

  test('falls back to the driver nested in the trip payload', () {
    expect(
      driverPhoneFrom(null, {
        'assignedDriver': {'mobileNumber': '9876543210'},
      }),
      '9876543210',
    );
  });

  test('falls back to flat trip keys', () {
    expect(driverPhoneFrom({}, {'driverPhone': '9876543210'}), '9876543210');
  });

  test('returns null when no usable number exists', () {
    expect(driverPhoneFrom({'phone': ''}, {'driverPhone': 'n/a'}), isNull);
    expect(driverPhoneFrom(null), isNull);
  });
}
