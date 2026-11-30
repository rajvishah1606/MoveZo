import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:movezo/features/address/model/recent_address_model.dart';
import 'package:movezo/features/address/provider/address_provider.dart';
import 'package:movezo/features/home/provider/home_provider.dart';
import 'package:movezo/routes/app_pages.dart';
import 'package:movezo/services/screens/place_search_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'test-token',
    });
  });

  testWidgets('saved drop selection opens drop details before fare details', (
    tester,
  ) async {
    final api = ApiService(
      client: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'data': {
              'addresses': [
                {
                  'id': 'drop-1',
                  'label': 'home',
                  'address': 'Saved drop address',
                  'pincode': '380015',
                  'city': 'Ahmedabad',
                  'state': 'Gujarat',
                  'country': 'India',
                  'latitude': 23.024,
                  'longitude': 72.541,
                },
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final homeProvider = HomeProvider();
    addTearDown(homeProvider.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: homeProvider),
          ChangeNotifierProvider(
            create: (_) => AddressProvider(apiService: api),
          ),
        ],
        child: MaterialApp(
          routes: {
            Routes.dropLocationSave: (context) {
              final selection =
                  ModalRoute.of(context)!.settings.arguments
                      as SelectedLocation;
              return Scaffold(body: Text('Drop details: ${selection.address}'));
            },
          },
          home: const PlaceSearchScreen(purpose: RecentAddressType.drop),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Saved drop address'));
    await tester.pumpAndSettle();

    expect(find.text('Drop details: Saved drop address'), findsOneWidget);
    expect(homeProvider.dropLocationController.text, isEmpty);
  });
}
