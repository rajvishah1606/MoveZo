import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/office_shifting/provider/office_shifting_provider.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_company_details_screen.dart';
import 'package:movezo/features/office_shifting/widgets/office_flow_widgets.dart';
import 'package:provider/provider.dart';

Finder _input(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(TextField),
);

bool _continueEnabled(WidgetTester tester) => tester
    .widget<OfficePrimaryButton>(
      find.byKey(const ValueKey('office-company-continue')),
    )
    .enabled;

Future<OfficeShiftingProvider> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(402, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final office = OfficeShiftingProvider();
  addTearDown(office.dispose);
  // No ProfileProvider: no saved GSTIN, nothing is verified.
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: office,
      child: const MaterialApp(home: OfficeShiftingCompanyDetailsScreen()),
    ),
  );
  await tester.pump();
  return office;
}

void main() {
  testWidgets('empty state shows placeholders and a disabled Continue', (
    tester,
  ) async {
    await _pump(tester);
    for (final hint in [
      'office_hint_company',
      'office_hint_gstin',
      'office_hint_contact_name',
      'office_hint_contact_number',
      'office_hint_role',
    ]) {
      expect(find.text(hint), findsOneWidget, reason: hint);
    }
    expect(_continueEnabled(tester), isFalse);
    expect(find.text('office_required_field'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Continue enables once the three required fields are filled', (
    tester,
  ) async {
    await _pump(tester);
    await tester.enterText(_input('office-company-name'), 'Movezo');
    await tester.enterText(_input('office-contact-name'), 'Asha');
    await tester.pump();
    expect(_continueEnabled(tester), isFalse);

    await tester.enterText(_input('office-contact-number'), '98765');
    await tester.pump();
    expect(_continueEnabled(tester), isTrue);
    // A partial number is not flagged while typing...
    expect(find.text('office_phone_invalid'), findsNothing);

    // ...but Continue shows the inline error and stays on the page.
    await tester.tap(find.byKey(const ValueKey('office-company-continue')));
    await tester.pump();
    expect(find.text('office_phone_invalid'), findsOneWidget);
    expect(find.byType(OfficeShiftingCompanyDetailsScreen), findsOneWidget);
  });

  testWidgets('a complete but invalid GSTIN shows its inline error', (
    tester,
  ) async {
    await _pump(tester);
    await tester.enterText(_input('office-gstin'), '24ABCDE1234F1Z');
    await tester.pump();
    expect(find.text('office_gstin_invalid'), findsNothing);

    await tester.enterText(_input('office-gstin'), 'ABCDE1234F1Z524');
    await tester.pump();
    expect(find.text('office_gstin_invalid'), findsOneWidget);

    await tester.enterText(_input('office-gstin'), '');
    await tester.pump();
    // GSTIN is optional.
    expect(find.text('office_gstin_invalid'), findsNothing);
    expect(find.text('office_required_field'), findsNothing);
  });
}
