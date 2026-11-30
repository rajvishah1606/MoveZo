import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/order/model/order_details.dart';

PricingEstimateResponse _estimate() => PricingEstimateResponse.fromApi({
  'data': {
    'estimateId': 'e',
    'currency': 'INR',
    'route': {
      'pickup': {'address': 'Swastik Char Rasta', 'lat': 23, 'lng': 72},
      'drop': {'address': 'Airport Road', 'lat': 24, 'lng': 73},
    },
    'shipment': {
      'weightKg': 500,
      'goodsType': 'furniture',
      'fragileItems': true,
      'mediaUrls': ['shipments/a.jpg'],
    },
    'options': {},
    'vehicles': [
      {
        'vehicleClass': 'three_wheeler',
        'total': 620,
        'breakdown': {
          'baseFare': 300,
          'distanceFare': 250,
          'loaderCharge': 100,
          'protectionCharge': 49,
          'discounts': {'smartReturn': 40, 'ecoDelivery': 39},
        },
      },
      {'vehicleClass': 'bike', 'total': 180, 'breakdown': {}},
    ],
  },
});

void main() {
  test('falls back to the booking estimate for the assigned vehicle', () {
    final details = OrderDetails.from(
      orderLabel: 'ORD-1',
      statusLabel: 'In transit',
      estimate: _estimate(),
      assignedVehicle: {
        'vehicleClass': 'three_wheeler',
        'registrationNumber': 'GJ01AB1234',
      },
      assignedDriver: {'name': 'Raj'},
    );

    expect(details.pickupAddress, 'Swastik Char Rasta');
    expect(details.goodsType, 'furniture');
    expect(details.weightKg, 500);
    expect(details.fragile, isTrue);
    expect(details.photoUrls.single, endsWith('/shipments/a.jpg'));
    expect(details.registration, 'GJ01AB1234');
    expect(details.driverName, 'Raj');
    expect(details.baseFare, 300);
    expect(details.distanceFare, 250);
    expect(details.loaderCharge, 100);
    expect(details.insurance, 49);
    expect(details.discount, 79);
    expect(details.total, 620);
  });

  test('trip API values win and missing values stay null', () {
    final details = OrderDetails.from(
      orderLabel: 'ORD-1',
      statusLabel: 'In transit',
      estimate: _estimate(),
      trip: {
        'data': {
          'route': {
            'pickup': {'address': 'API pickup'},
          },
          'receiver': {'name': 'Jayesh', 'phone': '8866937834'},
          'pricing': {'total': 700},
          'payment': {'method': 'upi', 'status': 'paid'},
        },
      },
    );

    expect(details.pickupAddress, 'API pickup');
    expect(details.receiverName, 'Jayesh');
    expect(details.receiverPhone, '8866937834');
    expect(details.total, 700);
    expect(details.paymentMethod, 'upi');
    expect(details.paymentStatus, 'paid');
    // Two quotes and no assigned class: no fare is guessed from the estimate.
    expect(details.baseFare, isNull);
    expect(details.driverName, isNull);
  });

  test('lists stops from the trip, falling back to the estimate', () {
    final estimate = PricingEstimateResponse.fromApi({
      'data': {
        'route': {
          'pickup': {'address': 'Pickup', 'lat': 23, 'lng': 72},
          'stops': [
            {'address': 'Estimate Stop', 'lat': 23.1, 'lng': 72.1},
          ],
          'drop': {'address': 'Drop', 'lat': 24, 'lng': 73},
        },
        'vehicles': [],
      },
    });

    final fromEstimate = OrderDetails.from(
      orderLabel: 'ORD-1',
      statusLabel: 'In transit',
      estimate: estimate,
    );
    expect(fromEstimate.stopAddresses, ['Estimate Stop']);

    final fromTrip = OrderDetails.from(
      orderLabel: 'ORD-1',
      statusLabel: 'In transit',
      estimate: estimate,
      trip: {
        'route': {
          'stops': [
            {'address': 'Trip Stop 1'},
            'Trip Stop 2',
          ],
        },
      },
    );
    expect(fromTrip.stopAddresses, ['Trip Stop 1', 'Trip Stop 2']);
  });

  test('while searching: chosen vehicle, receiver and load fill the page', () {
    final multi = PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'e',
        'currency': 'INR',
        'route': {
          'pickup': {'address': 'A', 'lat': 23, 'lng': 72},
          'drop': {'address': 'B', 'lat': 24, 'lng': 73},
        },
        'shipment': {},
        'options': {},
        'vehicles': [
          {'vehicleClass': 'two_wheeler', 'total': 200, 'breakdown': {}},
          {
            'vehicleClass': 'pickup_8ft',
            'total': 900,
            'breakdown': {'baseFare': 500, 'distanceFare': 400},
          },
        ],
      },
    });
    final details = OrderDetails.from(
      orderLabel: '#AB12CD34',
      statusLabel: 'Finding driver',
      // GET /loads/{id} shape: goods.type, no trip yet.
      trip: {
        'type': 'instant',
        'goods': {'type': 'electronics', 'weightKg': 120},
      },
      estimate: multi,
      bookingVehicleClass: 'pickup_8ft',
      bookingVehicleName: 'Pickup 8 ft',
      bookingReceiverName: 'Asha',
      bookingReceiverPhone: '9876543210',
    );

    expect(details.goodsType, 'electronics');
    expect(details.vehicleLabel, 'Pickup 8 ft');
    expect(details.receiverName, 'Asha');
    expect(details.receiverPhone, '9876543210');
    // The chosen vehicle's quote, not the cheapest one.
    expect(details.total, 900);
    expect(details.baseFare, 500);
    expect(details.driverName, isNull);
  });
}
