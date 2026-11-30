import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/order/model/order_details.dart';
import 'package:movezo/features/order/model/trip_fare.dart';

/// Shape of `GET /api/v2/trips/3` (2026-11-19).
Map<String, dynamic> _tripResponse() => {
  'status': true,
  'statusCode': 200,
  'data': {
    'id': 3,
    'bookingReference': 'ORD-65',
    'status': 'assigned',
    'pickup': {
      'lat': 23.0125684,
      'lng': 72.522835,
      'address': 'Titanium city center corporate offices, Ahmedabad',
    },
    'drop': {
      'lat': 23.0497594,
      'lng': 72.51673,
      'address': 'Thaltej Rd, Ahmedabad',
    },
    'vehicle': {
      'id': 8,
      'vehicleClass': 'two_wheeler_scooter',
      'registrationNumber': 'KA18S0914',
    },
    'driver': {'id': 17, 'fullName': 'suresh patel', 'phone': '+919758638569'},
    'fareDetails': {
      'available': true,
      'status': 'estimated',
      'currency': 'INR',
      'unit': 'major',
      'tripFare': 124.81,
      'fareWithoutTax': 130.06,
      'movezoFee': 5.25,
      'tax': {
        'type': 'GST',
        'amount': 0.94,
        'ratePercent': 18,
        'cgst': 0.47,
        'sgst': 0.47,
        'igst': 0,
      },
      'totalFare': 131,
    },
    'contacts': {
      'pickup': {'available': false, 'name': null, 'phone': null},
      'drop': {'available': true, 'name': 'Rajvi Shah', 'phone': '9876543210'},
    },
    'stops': [],
    'startedAt': null,
    'completedAt': null,
  },
  'meta': {},
};

void main() {
  test('TripFare reads fareDetails with a GST tax object', () {
    final fare = TripFare.fromTrip(
      _tripResponse()['data'] as Map<String, dynamic>,
    );
    expect(fare.tripFare, 124.81);
    expect(fare.movezoFee, 5.25);
    expect(fare.fareWithoutTax, 130.06);
    expect(fare.taxType, 'GST');
    expect(fare.taxRatePercent, 18);
    expect(fare.taxAmount, 0.94);
    expect(fare.cgst, 0.47);
    expect(fare.sgst, 0.47);
    expect(fare.igst, 0);
    expect(fare.total, 131);
    expect(fare.isEstimated, isTrue);
  });

  test('legacy numeric tax and total still parse', () {
    final fare = TripFare.fromTrip({
      'pricing': {'total': 1420, 'serviceTax': 12, 'subTotal': 1408},
    });
    expect(fare.total, 1420);
    expect(fare.taxAmount, 12);
    expect(fare.fareWithoutTax, 1408);
    expect(fare.taxType, isNull);
  });

  test('unavailable fare and contacts yield nothing', () {
    expect(
      TripFare.fromTrip({
        'fareDetails': {'available': false, 'totalFare': 10},
      }).hasAny,
      isFalse,
    );
    final data = _tripResponse()['data'] as Map<String, dynamic>;
    expect(TripContact.fromTrip(data, 'pickup').isEmpty, isTrue);
    final drop = TripContact.fromTrip(data, 'drop');
    expect(drop.name, 'Rajvi Shah');
    expect(drop.phone, '9876543210');
  });

  test('Order details maps the trip response fare and details', () {
    final details = OrderDetails.from(
      orderLabel: 'ORD-65',
      statusLabel: 'Assigned',
      trip: _tripResponse(),
    );
    expect(details.total, 131);
    expect(details.apiFare.hasAny, isTrue);
    expect(details.apiFare.movezoFee, 5.25);
    expect(details.receiverName, 'Rajvi Shah');
    expect(details.receiverPhone, '9876543210');
    expect(details.senderName, isNull);
    expect(details.driverName, 'Suresh Patel');
    expect(details.driverPhone, '+919758638569');
    expect(details.registration, 'KA18S0914');
    expect(details.vehicleLabel, 'two_wheeler_scooter');
    expect(details.pickupAddress, contains('Titanium'));
    expect(details.dropAddress, contains('Thaltej'));
  });
}
