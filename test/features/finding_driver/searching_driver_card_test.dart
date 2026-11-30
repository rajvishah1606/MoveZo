import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/finding_driver/screens/finding_driver_screen.dart';

void main() {
  final start = DateTime(2026, 11, 19, 18, 0);

  Future<void> pump(WidgetTester tester, Duration elapsed) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SearchingDriverCard(
          startedAt: start,
          now: () => start.add(elapsed),
        ),
      ),
    ),
  );

  List<double> segments(WidgetTester tester) => [
    for (var i = 0; i < 3; i++)
      tester
          .widget<LinearProgressIndicator>(
            find.byKey(ValueKey('finding-driver-accept-progress-$i')),
          )
          .value!,
  ];

  Finder time() => find.byKey(const ValueKey('finding-driver-accept-time'));

  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('starts with three empty one-minute segments at 3:00', (
    tester,
  ) async {
    await pump(tester, Duration.zero);
    await tester.pump(const Duration(seconds: 1));
    // Tests run without easy_localization, so `.tr()` returns the key.
    expect(find.text('searching_drivers_nearby'), findsOneWidget);
    expect(tester.widget<Text>(time()).data, '3:00');
    expect(segments(tester), [0, 0, 0]);
    await unmount(tester);
  });

  testWidgets('fills segment by segment as minutes pass', (tester) async {
    await pump(tester, const Duration(minutes: 1, seconds: 30));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<Text>(time()).data, '1:30');
    final fill = segments(tester);
    expect(fill[0], 1);
    expect(fill[1], closeTo(0.5, 0.001));
    expect(fill[2], 0);
    await unmount(tester);
  });

  testWidgets('after 3 minutes every segment is full and it keeps searching', (
    tester,
  ) async {
    await pump(tester, const Duration(minutes: 4));
    await tester.pump(const Duration(seconds: 1));
    expect(segments(tester), [1, 1, 1]);
    expect(find.text('waiting_driver_longer'), findsOneWidget);
    expect(time(), findsNothing);
    await unmount(tester);
  });
}
