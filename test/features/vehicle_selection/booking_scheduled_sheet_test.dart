import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/vehicle%20selection/booking_scheduled_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  // One test per file: EasyLocalization renders only the first one.
  testWidgets(
    'Booking Scheduled sheet shows the slot and returns My Bookings',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      BookingScheduledChoice? choice;
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          fallbackLocale: const Locale('en'),
          startLocale: const Locale('en'),
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () async {
                      choice = await showBookingScheduledSheet(
                        context,
                        pickup: '404P, Panch Hatdi Bazaar Area, Kalol',
                        drop: 'Panchvati, Ambika Nagar, Kalol',
                        distanceKm: 2,
                        slotStart: DateTime(2026, 12, 1, 10),
                        fare: '₹117',
                      );
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('booking-scheduled-sheet')),
        findsOneWidget,
      );
      expect(find.text('Booking Scheduled!'), findsOneWidget);
      expect(find.text('₹117'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('booking-scheduled-slot')),
        findsOneWidget,
      );
      expect(find.textContaining('₹20'), findsNothing);

      await tester.tap(find.text('My Bookings'));
      await tester.pumpAndSettle();
      expect(choice, BookingScheduledChoice.myBookings);
    },
  );
}
