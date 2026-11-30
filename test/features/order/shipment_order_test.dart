import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/utils/name_format.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';

void main() {
  test('driver name starts each word with a capital letter', () {
    final order = ShipmentOrder.fromJson({
      'tripId': 90,
      'driver': {'fullName': '  ramesh   kumar '},
    });

    expect(order.driverName, 'Ramesh Kumar');
    expect(capitalizeName('mcDonald dsouza'), 'McDonald Dsouza');
    expect(capitalizeName(''), '');
  });

  test('parses ordered stops between pickup and drop', () {
    final order = ShipmentOrder.fromJson({
      'tripId': 81,
      'status': 'completed',
      'route': {
        'pickup': {'address': 'Ahmedabad Warehouse'},
        'stops': [
          {'address': 'Stop One'},
          'Stop Two',
          {'address': ''},
        ],
        'drop': {'address': 'Mumbai Delivery Hub'},
      },
    });

    expect(order.pickupLocationKey, 'Ahmedabad Warehouse');
    expect(order.stopLocations, ['Stop One', 'Stop Two']);
    expect(order.dropoffLocationKey, 'Mumbai Delivery Hub');
  });

  test('single-drop trips have no stops', () {
    final order = ShipmentOrder.fromJson({
      'tripId': 82,
      'pickup': 'A',
      'drop': 'B',
    });

    expect(order.stopLocations, isEmpty);
  });

  test('reads the invoice number from flat or nested invoice data', () {
    expect(
      ShipmentOrder.fromJson({
        'tripId': 1,
        'invoiceNumber': 'INV-1',
      }).invoiceNumber,
      'INV-1',
    );
    expect(
      ShipmentOrder.fromJson({
        'tripId': 2,
        'invoice': {'number': 'INV-2'},
      }).invoiceNumber,
      'INV-2',
    );
    expect(ShipmentOrder.fromJson({'tripId': 3}).invoiceNumber, isNull);
  });
}
