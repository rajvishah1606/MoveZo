import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/address/provider/address_provider.dart';
import 'package:movezo/features/office_shifting/screens/office_site_details_screen.dart';
import 'package:provider/provider.dart';

class _SavedAddressApi extends ApiService {
  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async => {
    'data': {
      'addresses': [
        {
          'id': 'addr-1',
          'label': 'office',
          'houseApartmentShop': '7th Floor',
          'society': 'Titanium Heights',
          'address': 'Titanium Heights, Prahlad Nagar, Ahmedabad',
          'city': 'Ahmedabad',
          'state': 'Gujarat',
          'pincode': '380015',
          'name': 'Riya Shah',
          'phone': '9876543210',
          'latitude': 23.0120,
          'longitude': 72.5108,
        },
      ],
    },
  };
}

void main() {
  testWidgets('saved addresses load from the API and fill the drop site', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    OfficeSiteSelection? result;

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AddressProvider(apiService: _SavedAddressApi()),
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.push<OfficeSiteSelection>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const OfficeSiteDetailsScreen(
                      initialSelection: OfficeSiteSelection(
                        address: 'Airport Road',
                        latitude: 23.07,
                        longitude: 72.63,
                      ),
                      isPickup: false,
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Real API data replaces the old hardcoded placeholder cards.
    expect(find.text('Office'), findsOneWidget);
    expect(find.text('Riya Shah  •  9876543210'), findsOneWidget);
    expect(
      find.text('4140 Parker Rd. Allentown, New Mexico 31134'),
      findsNothing,
    );

    final card = find.text('Titanium Heights, Prahlad Nagar, Ahmedabad').last;
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.address, 'Titanium Heights, Prahlad Nagar, Ahmedabad');
    expect(result!.latitude, 23.0120);
    expect(result!.longitude, 72.5108);
    expect(result!.pin, '380015');
    expect(result!.city, 'Ahmedabad');
    expect(result!.officeFlatNo, '7th Floor');
    expect(result!.buildingTower, 'Titanium Heights');
  });

  testWidgets('lift starts off and How Many Floors follows it', (tester) async {
    await tester.binding.setSurfaceSize(const Size(402, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: OfficeSiteDetailsScreen(
          initialSelection: OfficeSiteSelection(
            address: 'Airport Road',
            latitude: 23.07,
            longitude: 72.63,
          ),
          isPickup: true,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('How Many Floors'), findsNothing);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('How Many Floors'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('How Many Floors'), findsNothing);
  });

  testWidgets('Office/Unit and Building are optional on Submit', (
    tester,
  ) async {
    OfficeSiteSelection? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.push<OfficeSiteSelection>(
                context,
                MaterialPageRoute(
                  builder: (_) => const OfficeSiteDetailsScreen(
                    initialSelection: OfficeSiteSelection(
                      address: 'Airport Road',
                      latitude: 23.07,
                      longitude: 72.63,
                    ),
                    isPickup: true,
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.address, 'Airport Road');
    expect(result!.officeFlatNo, isEmpty);
    expect(result!.buildingTower, isEmpty);
    expect(result!.liftAvailable, isFalse);
  });
}
