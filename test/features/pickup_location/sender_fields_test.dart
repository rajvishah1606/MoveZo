import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/address/provider/address_provider.dart';
import 'package:movezo/features/home/provider/home_provider.dart';
import 'package:movezo/features/pickup_location/screens/pickup_location_save.dart';
import 'package:movezo/services/screens/place_search_screen.dart';
import 'package:provider/provider.dart';

class _Api extends ApiService {
  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async => {
    'status': true,
    'data': [],
  };
}

void main() {
  testWidgets('sender fields show neutral hints, never a real name/number', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final previousOnError = FlutterError.onError;
    // Hint text only; test fonts overflow real layouts.
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('RenderFlex overflowed')) return;
      previousOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => HomeProvider()),
          ChangeNotifierProvider(
            create: (_) => AddressProvider(apiService: _Api()),
          ),
        ],
        child: MaterialApp(
          onGenerateRoute: (settings) => MaterialPageRoute(
            settings: const RouteSettings(
              arguments: SelectedLocation(
                address: '100 Feet Anand Nagar Rd, Ahmedabad',
                latitude: 23.0125,
                longitude: 72.5228,
              ),
            ),
            builder: (_) => const PickUpLoactionSave(),
          ),
        ),
      ),
    );
    await tester.pump();

    String? hintIn(String key) => tester
        .widget<TextField>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(TextField),
          ),
        )
        .decoration
        ?.hintText;

    // Tests run without easy_localization, so `.tr()` returns the key.
    expect(hintIn('pickup-sender-name'), 'sender_name_hint');
    expect(hintIn('pickup-sender-mobile'), 'receiver_phone_hint');
    expect(find.text('Rajvi Shah'), findsNothing);
    expect(find.text('9876543210'), findsNothing);
  });
}
