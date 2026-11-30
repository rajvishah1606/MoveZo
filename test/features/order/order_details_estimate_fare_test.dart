import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/order/model/order_details.dart';

void main() {
  test('estimate fare lists every charge and adds up to the net fare', () {
    final estimate = PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'e1',
        'vehicles': [
          {
            'vehicleClass': 'two_wheeler_ev',
            'total': 180,
            'breakdown': {
              'baseFare': 60,
              'distanceFare': 50,
              'fuel': 10,
              'toll': 5,
              'commission': 15,
              'weightCharge': 8,
              'discounts': {'smartReturn': 10},
            },
          },
        ],
      },
    });
    final details = OrderDetails.from(
      orderLabel: 'x',
      statusLabel: 'Searching',
      estimate: estimate,
      bookingVehicleClass: 'two_wheeler_ev',
    );
    final fare = details.estimateFare!;
    // Charges (148) + remainder row for taxes/other = trip fare (190).
    final charges = fare.charges.fold<double>(0, (sum, l) => sum + l.amount);
    expect(charges, closeTo(fare.tripFare, 0.001));
    expect(fare.tripFare - fare.totalSavings, closeTo(180, 0.001));
    expect(fare.payable, 180);
    expect(fare.charges.map((l) => l.labelKey), contains('fare_line_fuel'));
    expect(fare.charges.map((l) => l.labelKey), contains('fare_line_toll'));
  });
}
