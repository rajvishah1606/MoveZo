import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/fare%20estimation/model/pricing_estimate_request.dart';

PricingEstimateRequest _request(bool? otpRequired) => PricingEstimateRequest(
  vehicleClass: 'two_wheeler',
  distanceKm: 2,
  pickup: const PricingPoint(address: 'A', pin: '382721', lat: 23.2, lng: 72.5),
  drop: const PricingPoint(address: 'B', pin: '382721', lat: 23.3, lng: 72.5),
  scheduledAt: DateTime.utc(2026, 12, 1, 5),
  weightKg: 5,
  goodsType: 'commercial',
  fragileItems: false,
  ecoDelivery: false,
  smartReturnSaver: false,
  pickupFlexibilityHours: 0,
  capacityShare: false,
  loaderCount: 0,
  protectShipment: false,
  termsAccepted: true,
  toll: 0,
  flexibleReturn: false,
  otpRequired: otpRequired,
);

void main() {
  test('OTP flags are sent only when the customer turns OTP off', () {
    // Live rejects unknown fields (400, G-10), so "with OTP" sends nothing.
    expect(
      PricingEstimateRequest.otpFlagFor(offered: true, withOtp: true),
      isNull,
    );
    expect(
      PricingEstimateRequest.otpFlagFor(offered: false, withOtp: false),
      isNull,
    );
    expect(
      PricingEstimateRequest.otpFlagFor(offered: true, withOtp: false),
      isFalse,
    );

    final withOtp = _request(null).toJson();
    expect(withOtp.containsKey('pickupOtpRequired'), isFalse);
    expect(withOtp.containsKey('deliveryOtpRequired'), isFalse);

    final withoutOtp = _request(false).toJson();
    expect(withoutOtp['pickupOtpRequired'], isFalse);
    expect(withoutOtp['deliveryOtpRequired'], isFalse);
  });
}
