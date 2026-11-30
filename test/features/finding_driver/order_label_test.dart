import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';

void main() {
  test('one booking keeps one number after a driver is assigned', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    provider.setLoadId('168');
    expect(provider.orderLabel, '#168');

    provider.handleServerEvent('driver:assigned', {
      'data': {'loadId': '168', 'tripId': 30, 'status': 'assigned'},
    });
    expect(provider.orderLabel, '#168');

    // The server's own reference wins once the trip carries it.
    provider.applyTripSnapshot({'id': 30, 'bookingReference': 'ORD-168'});
    expect(provider.orderLabel, 'ORD-168');
  });
}
