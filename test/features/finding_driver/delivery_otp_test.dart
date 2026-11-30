import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';

FindingDriverProvider _provider() =>
    FindingDriverProvider(apiService: ApiService());

void main() {
  group('deliveryOtpFrom', () {
    test('reads the drop OTP keys the backend may use', () {
      for (final payload in <Map<String, dynamic>>[
        {'deliveryOtp': '48213'},
        {'deliveryOTP': 48213},
        {'receiverOtp': '48213'},
        {'dropOtp': '48213'},
        {
          'delivery': {'otp': '48213'},
        },
        {
          'epod': {'deliveryOtp': '48213'},
        },
        {
          'otp': {'delivery': '48213'},
        },
      ]) {
        expect(
          FindingDriverProvider.deliveryOtpFrom(payload),
          '48213',
          reason: '$payload',
        );
      }
    });

    test('never treats the pickup OTP or a plain otp as the drop OTP', () {
      expect(
        FindingDriverProvider.deliveryOtpFrom({
          'pickupOtp': '11111',
          'otp': '22222',
        }),
        isNull,
      );
      expect(
        FindingDriverProvider.deliveryOtpFrom({'deliveryOtp': '12'}),
        isNull,
      );
    });
  });

  test('delivery:otp socket event shows the drop OTP for that trip', () {
    final provider = _provider();
    addTearDown(provider.dispose);
    provider.handleServerEvent('delivery:otp', {
      'data': {'tripId': 3, 'otp': '73914'},
    });
    expect(provider.deliveryOtpForTrip(3), '73914');
    expect(provider.deliveryOtpForTrip(4), isNull);
  });

  test('realtime delivery:otp event shows the drop OTP for that trip', () {
    final provider = _provider();
    addTearDown(provider.dispose);
    provider.handleRealtimeEvent('delivery:otp', {
      'tripId': 3,
      'code': '84726',
    });
    expect(provider.deliveryOtpForTrip(3), '84726');
  });

  test('trip:status carrying deliveryOtp sets it', () {
    final provider = _provider();
    addTearDown(provider.dispose);
    provider.handleServerEvent('trip:status', {
      'data': {
        'tripId': 3,
        'status': 'in_transit',
        'uiStatus': 'in_transit',
        'deliveryOtpRequired': true,
        'deliveryOtp': '55123',
      },
    });
    expect(provider.deliveryOtpForTrip(3), '55123');
    expect(provider.deliveryOtpRequired, isTrue);
  });

  test('a polled trip snapshot sets the drop OTP and OTP flags', () {
    final provider = _provider();
    addTearDown(provider.dispose);
    provider.applyTripSnapshot({
      'data': {
        'id': 3,
        'status': 'in_transit',
        'pickupOtpRequired': false,
        'deliveryOtpRequired': true,
        'delivery': {'otp': '90817'},
      },
    });
    expect(provider.deliveryOtpForTrip(3), '90817');
    expect(provider.deliveryOtpRequired, isTrue);
    expect(provider.pickupOtpRequired, isFalse);
  });

  test('a new booking forgets the previous drop OTP', () {
    final provider = _provider();
    addTearDown(provider.dispose);
    provider.handleServerEvent('delivery:otp', {
      'data': {'tripId': 3, 'otp': '73914'},
    });
    provider.prepareBooking(
      PricingEstimateResponse.fromApi({
        'data': {
          'estimateId': 'e',
          'currency': 'INR',
          'route': {
            'pickup': {'address': 'A', 'pin': '1', 'lat': 23, 'lng': 72},
            'drop': {'address': 'B', 'pin': '2', 'lat': 24, 'lng': 73},
          },
          'options': {},
          'vehicles': [],
        },
      }),
    );
    expect(provider.deliveryOtpForTrip(3), isNull);
  });
}
