import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/home/screens/coming_soon_screen.dart';

/// Opens [ComingSoonScreen] on top of a host page, as the services grid does
/// for a launched tile without its own route.
Future<List<String>> _open(WidgetTester tester) async {
  final notified = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ComingSoonScreen(
                titleKey: 'marketplace',
                imagePath: 'assets/images/other4.png',
                onNotify: () => notified.add('notify'),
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
  expect(find.byType(ComingSoonScreen), findsOneWidget);
  return notified;
}

void main() {
  testWidgets('Notify me notifies and closes the page', (tester) async {
    final notified = await _open(tester);

    await tester.tap(find.byKey(const ValueKey('coming-soon-notify')));
    await tester.pumpAndSettle();

    expect(find.byType(ComingSoonScreen), findsNothing);
    expect(notified, ['notify']);
  });

  testWidgets('Not now closes the page without notifying', (tester) async {
    final notified = await _open(tester);

    await tester.tap(find.byKey(const ValueKey('coming-soon-not-now')));
    await tester.pumpAndSettle();

    expect(find.byType(ComingSoonScreen), findsNothing);
    expect(notified, isEmpty);
  });
}
