import 'dart:async';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movezo/features/fare%20estimation/provider/fare_estimation_provider.dart';
import 'package:movezo/features/fare%20estimation/screens/fare_estimation_screen.dart';
import 'package:movezo/features/fare%20estimation/screens/schedule_pickup_screen.dart';
import 'package:movezo/features/profile/provider/profile_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../profile/profile_provider_test.dart' show FakeApiService;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('Upload Media reserves an exact 80px thumbnail lane', (
    tester,
  ) async {
    // Use a wide test surface so unrelated, pre-existing responsive overflows
    // do not obscure this vertical sizing assertion.
    tester.view.physicalSize = const Size(1000, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ChangeNotifierProvider<FareEstimationProvider>(
          create: (_) => _TestFareEstimationProvider(),
          child: const MaterialApp(
            home: FareEstimationScreen(
              pickupAddress: 'Pickup address',
              dropAddress: 'Drop address',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final surface = find.byKey(const ValueKey('fare-upload-media-surface'));
    await tester.scrollUntilVisible(
      surface,
      250,
      scrollable: find.byType(Scrollable).first,
    );

    expect(tester.getSize(surface).height, 110);
    expect(
      tester
          .getSize(find.byKey(const ValueKey('fare-upload-media-add')))
          .height,
      80,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('schedule flow shows the picked pickup day in the summary', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final scheduledAt = DateTime(now.year, now.month, now.day + 2, 10);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ChangeNotifierProvider<FareEstimationProvider>(
          create: (_) => _TestFareEstimationProvider(),
          child: MaterialApp(
            home: FareEstimationScreen(
              pickupAddress: 'Pickup address',
              dropAddress: 'Drop address',
              pickupLatLng: const LatLng(23.0225, 72.5714),
              dropLatLng: const LatLng(23.0305, 72.5804),
              scheduledAt: scheduledAt,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.textContaining(DateFormat('d MMM').format(scheduledAt)),
      findsNWidgets(2), // route summary + selected Schedule option
    );
  });

  testWidgets('every entry path offers Now / Schedule pickup time', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Opened from the To field / Add Stops: no scheduledAt passed in.
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ChangeNotifierProvider<FareEstimationProvider>(
          create: (_) => _TestFareEstimationProvider(),
          child: const MaterialApp(
            home: FareEstimationScreen(
              pickupAddress: 'Pickup address',
              dropAddress: 'Drop address',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('fare-pickup-time')), findsOneWidget);
    expect(find.byKey(const ValueKey('fare-pickup-now')), findsOneWidget);
    expect(find.byKey(const ValueKey('fare-pickup-schedule')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('fare-pickup-schedule')));
    await tester.pumpAndSettle();
    expect(find.byType(SchedulePickupScreen), findsOneWidget);
  });

  testWidgets('shipment thumbnail does not reload bytes on parent rebuild', (
    tester,
  ) async {
    var byteReads = 0;
    final pendingBytes = Completer<Uint8List>();
    Future<Uint8List> loadBytes() {
      byteReads++;
      return pendingBytes.future;
    }

    Widget buildHost(bool ecoDelivery) => MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            Text('Eco delivery: $ecoDelivery'),
            ShipmentMediaThumbnail(
              key: const ValueKey('shipment.jpg'),
              image: XFile('shipment.jpg'),
              onRemove: () {},
              bytesLoader: loadBytes,
            ),
          ],
        ),
      ),
    );

    await tester.pumpWidget(buildHost(false));
    expect(byteReads, 1);

    await tester.pumpWidget(buildHost(true));
    expect(byteReads, 1);
  });

  testWidgets('Upload Media shows the limit note and a camera/gallery sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ChangeNotifierProvider<FareEstimationProvider>(
          create: (_) => _TestFareEstimationProvider(),
          child: const MaterialApp(
            home: FareEstimationScreen(
              pickupAddress: 'Pickup address',
              dropAddress: 'Drop address',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final add = find.byKey(const ValueKey('fare-upload-media-add'));
    await tester.scrollUntilVisible(
      add,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.byKey(const ValueKey('fare-upload-media-note')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('fare-upload-media-count')))
          .data,
      '0/5',
    );

    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.byType(ShipmentMediaSourceSheet), findsOneWidget);
    expect(
      find.byKey(const ValueKey('fare-media-source-camera')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('fare-media-source-gallery')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('thumbnail shows (x) when idle and progress while uploading', (
    tester,
  ) async {
    var removed = 0;
    Widget host({double? progress}) => MaterialApp(
      home: Scaffold(
        body: ShipmentMediaThumbnail(
          key: const ValueKey('shipment.jpg'),
          image: XFile('shipment.jpg'),
          uploadProgress: progress,
          onRemove: progress == null ? () => removed++ : null,
          bytesLoader: () => Completer<Uint8List>().future,
        ),
      ),
    );

    await tester.pumpWidget(host());
    final remove = find.byKey(
      const ValueKey('fare-upload-media-remove-shipment.jpg'),
    );
    expect(remove, findsOneWidget);
    await tester.tap(remove);
    expect(removed, 1);

    await tester.pumpWidget(host(progress: 0.4));
    expect(remove, findsNothing);
    final indicator = tester.widgetList<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.any((widget) => widget.value == 0.4), isTrue);
  });

  testWidgets('Do you need loader? is hidden only for Up to 20 kg', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: const MaterialApp(
          home: FareEstimationScreen(
            pickupAddress: 'Pickup address',
            dropAddress: 'Drop address',
          ),
        ),
      ),
    );
    await tester.pump();
    // Weight chip for exactly [kg] (so 500 does not also match 2500).
    Finder band(int kg) => find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          RegExp('(^|\\D)$kg(\\D|\$)').hasMatch(widget.data ?? ''),
    );
    final loader = find.byKey(
      const ValueKey('fare-need-loader'),
      skipOffstage: false,
    );
    expect(loader, findsNothing);

    await tester.tap(band(500).first);
    await tester.pumpAndSettle();
    expect(loader, findsOneWidget);

    await tester.tap(band(750).first);
    await tester.pumpAndSettle();
    expect(loader, findsOneWidget);

    await tester.tap(band(20).first);
    await tester.pumpAndSettle();
    expect(loader, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Add More Details no longer offers cargo insurance', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ChangeNotifierProvider<FareEstimationProvider>(
          create: (_) => _TestFareEstimationProvider(),
          child: const MaterialApp(
            home: FareEstimationScreen(
              pickupAddress: 'Pickup address',
              dropAddress: 'Drop address',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -5000));
    await tester.pumpAndSettle();

    expect(find.text('Protect Shipment', skipOffstage: false), findsNothing);
    expect(find.text('Add Insurance', skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'No T&C on Add More Details; Choose Vehicle is enabled right away',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          fallbackLocale: const Locale('en'),
          child: ChangeNotifierProvider<FareEstimationProvider>(
            create: (_) => _TestFareEstimationProvider(),
            child: const MaterialApp(
              home: FareEstimationScreen(
                pickupAddress: 'Pickup address',
                dropAddress: 'Drop address',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey('fare-terms-checkbox'), skipOffstage: false),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('fare-terms-link'), skipOffstage: false),
        findsNothing,
      );
      final button = tester.widget<ElevatedButton>(
        find.byKey(const ValueKey('fare-choose-vehicle')),
      );
      expect(button.onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'receiver fields start empty; Use my details fills name and phone',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = FakeApiService()
        ..getResponse = {
          'data': {'name': 'Amit Shah', 'phone': '+91 98765-43210'},
        };
      final profile = ProfileProvider(apiService: api);

      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          fallbackLocale: const Locale('en'),
          child: ChangeNotifierProvider<ProfileProvider>.value(
            value: profile,
            child: const MaterialApp(
              home: FareEstimationScreen(
                pickupAddress: 'Pickup address',
                dropAddress: 'Drop address',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final phone = find.descendant(
        of: find.byKey(const ValueKey('fare-receiver-phone')),
        matching: find.byType(EditableText),
      );
      final name = find.descendant(
        of: find.byKey(const ValueKey('fare-receiver-name')),
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(name).controller.text, isEmpty);
      expect(tester.widget<EditableText>(phone).controller.text, isEmpty);

      final row = find.byKey(const ValueKey('fare-use-my-number'));
      await tester.scrollUntilVisible(
        row,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(row, findsOneWidget);

      await tester.tap(row);
      await tester.pump();
      expect(tester.widget<EditableText>(phone).controller.text, '9876543210');
      expect(tester.widget<EditableText>(name).controller.text, 'Amit Shah');

      await tester.tap(row);
      await tester.pump();
      expect(tester.widget<EditableText>(phone).controller.text, isEmpty);
      expect(tester.widget<EditableText>(name).controller.text, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Enter Weight defaults to 5 kg; a band chip fills the field', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: const MaterialApp(
          home: FareEstimationScreen(
            pickupAddress: 'Pickup address',
            dropAddress: 'Drop address',
          ),
        ),
      ),
    );
    await tester.pump();

    final field = find.byKey(const ValueKey('fare-weight-field'));
    String text() => tester.widget<TextField>(field).controller!.text;
    expect(text(), '5');

    await tester.tap(find.byKey(const ValueKey('fare-weight-up_to_500_kg')));
    await tester.pump();
    expect(text(), '500');

    await tester.enterText(field, '120');
    await tester.pump();
    expect(text(), '120');
    expect(
      find.byKey(const ValueKey('fare-need-loader'), skipOffstage: false),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

class _TestFareEstimationProvider extends FareEstimationProvider {
  @override
  Future<bool> fetchGoodsTypes() async => true;
}
