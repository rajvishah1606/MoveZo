import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/livetracking/model/epod_bundle.dart';

EpodBundle _bundle(Map<String, dynamic> invoice) => EpodBundle.fromResponse({
  'data': {'tripId': 7, 'epodSubmitted': true, 'invoice': invoice},
});

void main() {
  test('an invoice total of 14500 paise shows as 145 rupees', () {
    expect(_bundle({'totalAmount': 14500}).totalAmount, 145);
  });

  test('explicit paise keys are converted too', () {
    expect(_bundle({'totalAmountPaise': 14550}).totalAmount, 145.5);
  });

  test('totalFare from the trip API is already in rupees', () {
    expect(_bundle({'totalFare': 145}).totalAmount, 145);
  });
}
