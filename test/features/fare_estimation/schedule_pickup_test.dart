import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/utlis/delivery_slot.dart';
import 'package:movezo/features/fare%20estimation/screens/schedule_pickup_screen.dart';

void main() {
  final now = DateTime(2026, 11, 28, 11, 30);

  test('the six default slots read as the spec writes them', () {
    expect(
      [
        for (final hour in DeliverySlots.startHours)
          DeliverySlots.range(DateTime(2026, 11, 29, hour)),
      ],
      ['8–10 AM', '10 AM–12 PM', '12–2 PM', '2–4 PM', '4–6 PM', '6–8 PM'],
    );
  });

  test('a slot must start at least 60 minutes from now', () {
    List<int> hours(DateTime at) => [
      for (final start in DeliverySlots.openOn(now, now: at)) start.hour,
    ];
    expect(hours(DateTime(2026, 11, 28, 11)), [12, 14, 16, 18]);
    expect(hours(DateTime(2026, 11, 28, 11, 0, 1)), [14, 16, 18]);
    expect(hours(DateTime(2026, 11, 28, 17, 30)), isEmpty);
  });

  test('bookable days are today and the next seven', () {
    final days = DeliverySlots.days(now: now);
    expect(days.length, 8);
    expect(days.first, DateTime(2026, 11, 28));
    expect(days.last, DateTime(2026, 12, 5));
  });

  test('only a slot start is described as a slot', () {
    expect(
      DeliverySlots.describe(DateTime(2026, 11, 29, 10)),
      '29 Nov, 10 AM–12 PM',
    );
    expect(
      DeliverySlots.describe(DateTime(2026, 11, 29, 10, 30)),
      '29 Nov, 10:30 AM',
    );
  });

  /// Opens the screen and returns what it pops.
  Future<List<DateTime?>> open(
    WidgetTester tester, {
    required DateTime Function() clock,
    DateTime? initial,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final results = <DateTime?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(
              await Navigator.push<DateTime>(
                context,
                MaterialPageRoute(
                  builder: (_) => SchedulePickupScreen(
                    initial: initial,
                    pickupAddress: 'Prahladnagar, Ahmedabad',
                    dropAddress: 'Bodakdev, Ahmedabad',
                    now: clock,
                  ),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return results;
  }

  testWidgets('picking a day and slot returns the slot start', (tester) async {
    final results = await open(tester, clock: () => now);

    expect(find.text('Prahladnagar → Bodakdev'), findsOneWidget);
    // 8 AM and 10 AM have passed, 12 PM starts in only 30 minutes.
    for (final hour in [8, 10, 12]) {
      expect(find.byKey(ValueKey('schedule-slot-$hour')), findsNothing);
    }
    expect(find.byKey(const ValueKey('schedule-slot-14')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('schedule-day-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('schedule-slot-10')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('schedule-confirm')));
    await tester.pumpAndSettle();

    expect(results, [DateTime(2026, 11, 29, 10)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('late in the day it opens on tomorrow', (tester) async {
    await open(tester, clock: () => DateTime(2026, 11, 28, 19));

    expect(find.byKey(const ValueKey('schedule-slot-8')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('schedule-day-0')));
    await tester.pump();
    expect(find.byKey(const ValueKey('schedule-no-slots')), findsOneWidget);
  });

  testWidgets('a slot that closes before Confirm is refused', (tester) async {
    var time = now;
    final results = await open(
      tester,
      clock: () => time,
      initial: DateTime(2026, 11, 28, 14),
    );

    time = DateTime(2026, 11, 28, 13, 1);
    await tester.tap(find.byKey(const ValueKey('schedule-confirm')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(results, isEmpty);
    expect(find.byKey(const ValueKey('schedule-slot-14')), findsNothing);
  });
}
