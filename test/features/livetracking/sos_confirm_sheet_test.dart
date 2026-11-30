import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/livetracking/widgets/sos_confirm_sheet.dart';

void main() {
  testWidgets('SOS needs a category before anything can be sent', (
    tester,
  ) async {
    String? result = 'unset';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showSosConfirmSheet(context),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    FilledButton send() =>
        tester.widget(find.byKey(const ValueKey('sos-send')));
    expect(send().onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('sos-category-medical')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('sos-send')));
    await tester.pumpAndSettle();
    expect(result, 'medical');

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sos-dont-send')));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });
}
