import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/home_shifting/model/home_shifting_models.dart';
import 'package:movezo/features/home_shifting/provider/home_shifting_provider.dart';
import 'package:movezo/features/home_shifting/services/home_shifting_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Home Shifting submits the documented API sequence and dynamic IDs',
    () async {
      SharedPreferences.setMockInitialValues({
        'access_token': 'customer-token',
      });
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        expect(request.headers['Authorization'], 'Bearer customer-token');
        final path = request.url.path;

        if (path.endsWith('/home-shifting/bookings')) {
          return _json(201, {
            'data': {'bookingId': '101'},
          });
        }
        if (path.endsWith('/home-shifting/date-options')) {
          return _json(200, {
            'data': {
              'timeSlots': [
                {'code': '11:00-13:00', 'label': '11:00 AM - 1:00 PM'},
              ],
            },
          });
        }
        if (path.endsWith('/home-shifting/inventory/options')) {
          return _json(200, {
            'data': {
              'items': [
                {'code': 'sofa', 'name': 'Sofa', 'description': 'Seating'},
                {
                  'code': 'double_bed',
                  'name': 'Double Bed',
                  'description': 'Bedroom',
                },
              ],
            },
          });
        }
        if (path.endsWith('/home-shifting/options')) {
          return _json(200, {
            'data': {
              'recommendedVehicleClass': 'truck_14ft',
              'requiredLabourCount': 3,
              'vehicleOptions': [
                {
                  'vehicleClass': 'truck_14ft',
                  'name': 'Truck 14ft',
                  'eligible': true,
                  'recommended': true,
                  'estimatedFare': 7850,
                },
              ],
              'breakdown': {'vehicleFare': 4800},
              'estimatedTotal': 9801,
            },
          });
        }
        if (path.endsWith('/home-shifting/quote-bidding')) {
          return _json(200, {
            'data': {
              'currency': 'INR',
              'instantPrice': {
                'available': true,
                'recommended': true,
                'amount': 9801,
                'tags': ['Best price'],
              },
              'moverBidding': {
                'available': true,
                'tags': ['Verified movers'],
              },
            },
          });
        }
        return _json(request.method == 'POST' ? 201 : 200, {'data': {}});
      });

      final provider = HomeShiftingProvider(
        api: HomeShiftingApi(apiService: ApiService(client: client)),
      );
      addTearDown(provider.dispose);
      provider
        ..pickupLocation = const HomeShiftingLocation(
          address: 'Pickup',
          latitude: 23.0,
          longitude: 72.5,
        )
        ..dropLocation = const HomeShiftingLocation(
          address: 'Drop',
          latitude: 23.1,
          longitude: 72.6,
        )
        ..receiverController.text = 'Jayesh'
        ..phoneController.text = '9876543210';

      expect(await provider.submitDetails(), isTrue);
      expect(provider.bookingId, '101');
      expect(await provider.loadReferenceData(), isTrue);
      expect(provider.timeSlots.single.code, '11:00-13:00');
      // Only the four default items show; Bed reuses the API's code.
      expect(provider.inventoryOptions.map((option) => option.name), [
        'Bed',
        'Cupboard',
        'Table',
        'Fridge',
      ]);
      expect(provider.inventoryOptions.map((option) => option.code), [
        'double_bed',
        'cupboard',
        'table',
        'fridge',
      ]);
      provider.changeInventory('double_bed', 1);
      expect(await provider.submitDate(), isTrue);
      expect(await provider.submitInventory(), isTrue);
      // Terms are no longer pre-ticked: the customer must accept them.
      expect(await provider.submitServicesAndLoadOptions(), isFalse);
      provider.termsAccepted = true;
      expect(await provider.submitServicesAndLoadOptions(), isTrue);
      expect(provider.selectedVehicleClass, 'truck_14ft');
      expect(await provider.selectVehicleAndLoadQuote(), isTrue);
      expect(provider.quoteOptions?.instantAmount, 9801);
      expect(await provider.acceptInstantAndFindDriver(), isTrue);

      final paths = requests.map((request) => request.url.path).toList();
      expect(
        paths,
        containsAllInOrder([
          '/api/v2/shifting/home-shifting/bookings',
          '/api/v2/shifting/bookings/101/home-shifting/pickup-drop-details',
          '/api/v2/shifting/bookings/101/home-shifting/pickup-location',
          '/api/v2/shifting/bookings/101/home-shifting/drop-location',
          '/api/v2/shifting/home-shifting/date-options',
          '/api/v2/shifting/home-shifting/inventory/options',
          '/api/v2/shifting/bookings/101/home-shifting/date-availability',
          '/api/v2/shifting/bookings/101/home-shifting/inventory',
          '/api/v2/shifting/bookings/101/home-shifting/services',
          '/api/v2/shifting/bookings/101/home-shifting/options',
          '/api/v2/shifting/bookings/101/home-shifting/select-options',
          '/api/v2/shifting/bookings/101/home-shifting/quote-bidding',
          '/api/v2/shifting/bookings/101/home-shifting/quote-bidding/select',
          '/api/v2/shifting/bookings/101/home-shifting/instant-price/accept',
          '/api/v2/shifting/bookings/101/home-shifting/confirm',
          '/api/v2/shifting/bookings/101/home-shifting/find-driver',
        ]),
      );

      final selectBody =
          jsonDecode(
                requests
                    .firstWhere(
                      (request) => request.url.path.endsWith('select-options'),
                    )
                    .body,
              )
              as Map<String, dynamic>;
      expect(selectBody['vehicleClass'], 'truck_14ft');
      expect(selectBody['labourCount'], 3);
    },
  );
}

http.Response _json(int status, Map<String, dynamic> body) => http.Response(
  jsonEncode({'status': true, 'statusCode': status, ...body}),
  status,
  headers: {'content-type': 'application/json'},
);
