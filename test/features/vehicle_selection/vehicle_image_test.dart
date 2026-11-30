import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/widgets/vehicle_image.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/home_shifting/model/home_shifting_models.dart';
import 'package:movezo/features/vehicle selection/provider/vehicle_selection_provider.dart';

Map<String, dynamic> _quote(Map<String, dynamic> extra) => {
  'estimateId': 'e',
  'vehicleClass': 'pickup_8ft',
  'currency': 'INR',
  'total': 638,
  'savings': {},
  'breakdown': {},
  ...extra,
};

void main() {
  test('pricing vehicles read imageUrl and resolve relative keys', () {
    final relative = VehicleModel(
      VehicleQuote.fromJson(_quote({'imageUrl': 'vehicles/pickup_8ft.png'})),
    );
    expect(
      relative.imageUrl,
      '${ApiEndpoints.imageBaseUrl}vehicles/pickup_8ft.png',
    );

    final absolute = VehicleQuote.fromJson(
      _quote({'imageUrl': 'https://cdn.x/truck.png'}),
    );
    expect(absolute.imageUrl, 'https://cdn.x/truck.png');

    expect(VehicleQuote.fromJson(_quote({})).imageUrl, isEmpty);
  });

  test('full pricing response maps data.vehicles[].imageUrl', () {
    final estimate = PricingEstimateResponse.fromApi({
      'status': true,
      'statusCode': 201,
      'data': {
        'estimateId': 'est_1',
        'currency': 'INR',
        'route': {
          'pickup': {'address': 'A', 'pin': '380015', 'lat': 23, 'lng': 72},
          'drop': {'address': 'B', 'pin': '380059', 'lat': 23, 'lng': 72},
        },
        'options': {},
        'vehicles': [
          _quote({
            'vehicleClass': 'three_wheeler_cargo',
            'imageUrl': 'vehicles/three_wheeler.png',
          }),
          _quote({'vehicleClass': 'pickup_8ft', 'selected': true}),
        ],
      },
    });

    expect(estimate.vehicles.map((vehicle) => vehicle.imageUrl), [
      '${ApiEndpoints.imageBaseUrl}vehicles/three_wheeler.png',
      '',
    ]);
  });

  test('Home Shifting vehicle options read imageUrl', () {
    final option = HomeVehicleOption.fromJson({
      'vehicleClass': 'eicher_14ft',
      'imageUrl': 'vehicles/eicher.png',
    });
    expect(option.imageUrl, '${ApiEndpoints.imageBaseUrl}vehicles/eicher.png');
  });

  testWidgets('no imageUrl shows a placeholder, never a bundled image', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 80,
          height: 50,
          child: VehicleImage(imageUrl: ''),
        ),
      ),
    );
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.local_shipping_outlined), findsOneWidget);
  });

  test('webp vehicle images are used as-is (no extension filtering)', () {
    const key =
        'vehicle-types/bike111/primary/eae41eb3-307f-414a-886d-9af5017a6e3b.webp';
    expect(
      VehicleQuote.fromJson(_quote({'imageUrl': key})).imageUrl,
      '${ApiEndpoints.imageBaseUrl}$key',
    );
    expect(
      VehicleQuote.fromJson(
        _quote({'imageUrl': '${ApiEndpoints.imageBaseUrl}$key'}),
      ).imageUrl,
      '${ApiEndpoints.imageBaseUrl}$key',
    );
    expect(
      HomeVehicleOption.fromJson({'imageUrl': key}).imageUrl,
      '${ApiEndpoints.imageBaseUrl}$key',
    );
  });
}
