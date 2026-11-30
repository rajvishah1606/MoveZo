import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:movezo/features/address/model/address_listmodel.dart';
import 'package:movezo/features/address/provider/address_provider.dart';
import 'package:movezo/features/address/widgets/saved_address_list.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'test-token',
    });
  });

  testWidgets('lists saved addresses and selects the tapped one', (
    tester,
  ) async {
    final api = ApiService(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'data': {
              'addresses': [
                {
                  'id': 'a1',
                  'label': 'home',
                  'address': '4140 Parker Rd, Allentown',
                  'pincode': '380015',
                  'latitude': 23.0,
                  'longitude': 72.5,
                },
                {
                  'id': 'a2',
                  'label': 'office',
                  'address': '2972 Westheimer Rd, Santa Ana',
                  'pincode': '380016',
                },
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    AddressModel? picked;
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AddressProvider(apiService: api),
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SavedAddressList(onSelect: (a) => picked = a),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4140 Parker Rd, Allentown'), findsOneWidget);
    expect(find.text('2972 Westheimer Rd, Santa Ana'), findsOneWidget);

    await tester.tap(find.text('2972 Westheimer Rd, Santa Ana'));
    expect(picked?.id, 'a2');
  });
}
