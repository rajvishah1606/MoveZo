import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/utlis/input_validators.dart';

void main() {
  test('Indian pincode requires six digits and a non-zero first digit', () {
    expect(
      InputValidators.indianPincode('', 'required', 'invalid'),
      'required',
    );
    expect(
      InputValidators.indianPincode('012345', 'required', 'invalid'),
      'invalid',
    );
    expect(
      InputValidators.indianPincode('38001', 'required', 'invalid'),
      'invalid',
    );
    expect(
      InputValidators.indianPincode('380015', 'required', 'invalid'),
      isNull,
    );
  });

  test('city and state accept supported localized letters', () {
    expect(
      InputValidators.cityOrState('Ahmedabad', 'required', 'invalid'),
      isNull,
    );
    expect(
      InputValidators.cityOrState('અમદાવાદ', 'required', 'invalid'),
      isNull,
    );
    expect(
      InputValidators.cityOrState('Gujarat123', 'required', 'invalid'),
      'invalid',
    );
  });
}
