import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/utlis/eta_format.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/widgets/order_card_parts.dart';

class _Api extends ApiService {
  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async =>
      url == ApiEndpoints.activeTrip
      ? {'status': true, 'data': null}
      : {
          'data': {
            'items': [
              {'id': 9, 'status': 'cancelled'},
              {
                'id': 8,
                'status': 'in_transit',
                'driver': {'fullName': 'Harsh'},
              },
            ],
          },
        };
}

void main() {
  test('a running trip in history is the active one', () async {
    final provider = OrdersProvider(apiService: _Api());
    addTearDown(provider.dispose);
    await provider.loadOrders();
    expect(provider.activeOrder?.tripId, 8);
    expect(provider.ordersHistory.map((order) => order.tripId), [9, 8]);
  });

  test('a driver at the pickup is not shown as just assigned', () {
    final order = ShipmentOrder.fromJson({
      'id': 5,
      'status': 'arrived',
      'uiStatus': 'assigned',
      'driver': {'fullName': 'Harsh'},
    });
    expect(OrderStatusPill.styleFor(order).$1, 'order_status_driver_arrived');
  });

  test('an arrival window never starts in the past', () {
    final arrival = DateTime(2026, 11, 29, 14, 29);
    final now = DateTime(2026, 11, 29, 14, 28);
    expect(EtaFormat.arrivalWindow(arrival), '2:25–2:35 PM');
    expect(EtaFormat.arrivalWindow(arrival, now: now), '2:28–2:38 PM');
  });
}
