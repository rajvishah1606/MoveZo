import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:movezo/features/home_shifting/provider/home_shifting_provider.dart';
import 'package:movezo/features/home_shifting/model/home_shifting_models.dart';
import 'package:movezo/features/home_shifting/screens/home_shifting_flow_screens.dart';
import 'package:movezo/features/home_shifting/widgets/home_flow_widgets.dart';
import 'package:provider/provider.dart';
import 'package:movezo/features/vehicle%20selection/screens/vehicle_selection_screen.dart';
import 'package:movezo/features/livetracking/screens/epod_invoice_screen.dart';
import 'package:movezo/features/livetracking/screens/rate_trip_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:movezo/core/constants/common_images.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });
  final screens = <Widget>[
    const HomeShiftingDetailsScreen(),
    const HomeShiftingDateScreen(),
    const HomeShiftingInventoryScreen(),
    const HomeShiftingServicesScreen(),
    const HomeShiftingPaymentScreen(),
    const HomeShiftingPaymentScreen(remaining: true),
  ];

  for (final screen in screens) {
    testWidgets('${screen.runtimeType} fits the Figma width', (tester) async {
      tester.view.physicalSize = const Size(402, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => HomeShiftingProvider(),
          child: MaterialApp(home: screen),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      if (screen is HomeShiftingPaymentScreen) {
        expect(find.text('Pay Now'), findsOneWidget);
      } else {
        expect(find.text('Continue'), findsOneWidget);
      }
    });
  }

  testWidgets('location detail card follows the 402px Figma measurements', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => HomeShiftingProvider(),
        child: const MaterialApp(home: HomeShiftingDetailsScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Move Type & Size'), findsOneWidget);
    expect(find.text('1 RK'), findsOneWidget);
    expect(find.text('Few Items'), findsOneWidget);
    expect(find.text('Home Floor Type'), findsNWidgets(2));
    expect(find.text('Long Carry>75'), findsNWidgets(2));

    final cardSize = tester.getSize(
      find.byKey(const ValueKey('home_from_details_card')),
    );
    final fieldSize = tester.getSize(
      find.byKey(const ValueKey('home_from_location_field')),
    );
    final moveTypeSize = tester.getSize(
      find.byKey(const ValueKey('home_move_size_panel')),
    );
    expect(cardSize.width, 352);
    expect(fieldSize.width, 322);
    expect(fieldSize.height, greaterThanOrEqualTo(51));
    expect(moveTypeSize.width, 322);

    final receiverCard = tester.widget<HomeCard>(
      find.byKey(const ValueKey('home_receiver_details_card')),
    );
    expect(receiverCard.borderRadius, 10);
    expect(tester.takeException(), isNull);
  });

  testWidgets('location errors stay below the fields and floors follow lift', (
    tester,
  ) async {
    final provider = HomeShiftingProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: HomeShiftingDetailsScreen()),
      ),
    );
    await tester.pump();

    // Lift starts off, so floors are hidden until a lift is available.
    expect(provider.pickupLiftAvailable, isFalse);
    expect(provider.dropLiftAvailable, isFalse);
    expect(find.text('How Many Floors'), findsNothing);
    provider.update(() => provider.pickupLiftAvailable = true);
    await tester.pump();
    expect(find.text('How Many Floors'), findsOneWidget);
    provider.update(() => provider.dropLiftAvailable = true);
    await tester.pump();
    expect(find.text('How Many Floors'), findsNWidgets(2));

    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Please select the pick-up location'), findsOneWidget);
    expect(find.text('Please select the drop location'), findsOneWidget);
  });

  testWidgets('custom date and time render as selected design choices', (
    tester,
  ) async {
    final provider = HomeShiftingProvider()
      ..preferredTime = '16:45'
      ..customTimeLabel = '4:45 PM'
      ..preferredDate = DateTime(2026, 10, 12)
      ..customDateSelected = true;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: HomeShiftingDateScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('4:45 PM'), findsOneWidget);
    expect(find.text('Mon'), findsWidgets);
    expect(find.text('12 Oct'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('custom inventory renders dynamically with its details', (
    tester,
  ) async {
    final provider = HomeShiftingProvider()
      ..addCustomInventoryItem(
        title: 'Wooden cabinet',
        description: 'Large two-door cabinet',
        image: XFile.fromData(
          Uint8List.fromList(
            base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScL9WQAAAABJRU5ErkJggg==',
            ),
          ),
          name: 'cabinet.png',
          mimeType: 'image/png',
        ),
      );
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: HomeShiftingInventoryScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Other Item'), findsOneWidget);
    expect(find.text('Wooden cabinet'), findsOneWidget);
    expect(find.text('Large two-door cabinet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('date and time controls open functional pickers', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<HomeShiftingProvider>(
        create: (_) => HomeShiftingProvider(),
        child: const MaterialApp(home: HomeShiftingDateScreen()),
      ),
    );

    await tester.tap(find.image(const AssetImage(CommonImages.clock_Circle)));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.image(const AssetImage(CommonImages.calendar_icon)));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets('Services continue opens API vehicle and labour selection', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<HomeShiftingProvider>(
        create: (_) => _HomeFlowTestProvider(),
        child: const MaterialApp(home: HomeShiftingServicesScreen()),
      ),
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Vehicle Selection'), findsOneWidget);
    expect(find.text('Truck 14ft'), findsOneWidget);
    expect(find.text('Estimated Total'), findsOneWidget);
  });

  testWidgets(
    'location details and rebuilt vehicle screen fit reference width',
    (tester) async {
      tester.view.physicalSize = const Size(402, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: HomeLocationDetailsScreen(
            isPickup: true,
            address: 'Swastik Char Rasta',
            latitude: 23.0395,
            longitude: 72.5660,
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Submit'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(home: VehicleSelectionScreen()),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Vehicle Selection'), findsOneWidget);
      expect(
        find.textContaining('Vehicle pricing is unavailable'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('ePOD fits and exposes Support Dispute', (tester) async {
    tester.view.physicalSize = const Size(402, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: const MaterialApp(home: EpodInvoiceScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('btn_raise_dispute'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('btn_raise_dispute'));
    await tester.pumpAndSettle();
    expect(find.text('Support / Dispute'), findsOneWidget);
  });

  testWidgets('shared Rate Trip screen fits the exported viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: RateTripScreen()));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('rate_trip_title'), findsOneWidget);
  });
}

class _HomeFlowTestProvider extends HomeShiftingProvider {
  @override
  Future<bool> submitServicesAndLoadOptions() async {
    shiftingOptions = const HomeShiftingOptions(
      recommendedVehicleClass: 'truck_14ft',
      requiredLabourCount: 3,
      vehicleOptions: [
        HomeVehicleOption(
          vehicleClass: 'truck_14ft',
          name: 'Truck 14ft',
          eligible: true,
          recommended: true,
          estimatedFare: 7850,
        ),
      ],
      estimatedTotal: 9801,
      breakdown: {},
    );
    selectedVehicleClass = 'truck_14ft';
    selectedLabourCount = 3;
    notifyListeners();
    return true;
  }
}
