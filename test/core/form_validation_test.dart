import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/utlis/input_validators.dart';
import 'package:movezo/features/finding_driver/widgets/cancel_booking_sheets.dart';
import 'package:movezo/features/office_shifting/provider/office_shifting_provider.dart';
import 'package:movezo/features/registration/provider/registration_provider.dart';

void main() {
  const bad = 'bad';

  test('names accept every script and refuse digits', () {
    for (final name in ['Ravi', "D'Souza", 'Anne-Marie', 'रवि', 'રવિ']) {
      expect(InputValidators.personName(name, bad), isNull, reason: name);
    }
    for (final name in ['', 'R', 'Ravi2', '@ravi', 'a' * 31]) {
      expect(InputValidators.personName(name, bad), bad, reason: name);
    }
    expect(InputValidators.personName('', bad, optional: true), isNull);
  });

  test('business names, unit numbers and GSTIN follow their formats', () {
    expect(InputValidators.businessName('A & B Traders (2)', bad), isNull);
    expect(InputValidators.businessName('A', bad), bad);
    expect(InputValidators.unitNumber('B-12/3', bad), isNull);
    expect(InputValidators.unitNumber('', bad), isNull);
    expect(InputValidators.unitNumber('B#12', bad), bad);
    expect(InputValidators.unitNumber('1' * 21, bad), bad);
    expect(InputValidators.gstin('24ABCDE1234F1Z5', bad), isNull);
    expect(InputValidators.gstin('24abcde1234f1z5', bad), isNull);
    expect(InputValidators.gstin('24ABCDE1234', bad), bad);
    expect(InputValidators.gstin('', bad), isNull);
    expect(InputValidators.gstin('', bad, optional: false), bad);
  });

  test('a customer must be 18 on the day', () {
    final now = DateTime(2026, 11, 28);
    expect(InputValidators.isAdult(DateTime(2008, 11, 28), now: now), isTrue);
    expect(InputValidators.isAdult(DateTime(2008, 11, 29), now: now), isFalse);
  });

  test('places within 100 m are the same place', () {
    expect(InputValidators.isSamePlace(23, 72, 23.0005, 72), isTrue);
    expect(InputValidators.isSamePlace(23, 72, 23.002, 72), isFalse);
  });

  test('scheduled pickups stay within the bookable window', () {
    final now = DateTime(2026, 11, 28, 10, 30, 45);
    String? check(DateTime at) =>
        InputValidators.scheduleErrorKey(at, now: now);

    expect(check(DateTime(2026, 11, 28, 12)), isNull);
    // 10:00 has passed; 11:30 is not a slot but is also too soon.
    expect(check(DateTime(2026, 11, 28, 10)), 'v_schedule_lead');
    expect(check(DateTime(2026, 12, 5, 18)), isNull);
    expect(check(DateTime(2026, 12, 6, 8)), 'v_schedule_range');
    expect(check(DateTime(2026, 11, 29, 9)), 'v_schedule_slot');
    expect(check(DateTime(2026, 11, 29, 20)), 'v_schedule_slot');
  });

  test('signup names follow the rules; the server needs a last name', () {
    final provider = RegistrationProvider();
    addTearDown(provider.dispose);
    provider.firstName.text = 'R';
    expect(provider.fieldError(provider.firstName), 'v_first_name');
    provider.firstName.text = 'Ravi';
    expect(provider.fieldError(provider.firstName), isNull);
    expect(provider.fieldError(provider.lastName), 'v_last_name');
    provider.lastName.text = 'K';
    expect(provider.fieldError(provider.lastName), isNull);
  });

  test('office item counts stop at their limits', () {
    final provider = OfficeShiftingProvider();
    addTearDown(provider.dispose);
    provider
      ..changeInventory('Server', 80)
      ..changeInventory('Workstations', 900);
    expect(provider.inventory['Server'], 50);
    expect(provider.inventory['Workstations'], 500);
  });

  testWidgets('a reason that is not listed needs an explanation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: CancelReasonSheet(reasons: searchCancelReasons)),
      ),
    );
    final submit = find.byKey(const ValueKey('cancel-reason-submit'));
    await tester.tap(find.byKey(const ValueKey('cancel-reason-other')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('cancel-reason-note')),
      'why',
    );
    await tester.tap(submit);
    await tester.pump();

    expect(find.byKey(const ValueKey('cancel-note-error')), findsOneWidget);
  });

  test('every validation message is translated', () {
    Map<String, dynamic> load(String language) =>
        jsonDecode(
              File('assets/translations/$language.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    final english = load('en').keys.where((k) => k.startsWith('v_')).toSet();
    for (final language in ['hi', 'gu']) {
      expect(load(language).keys.toSet().containsAll(english), isTrue);
    }
    final used = RegExp(r"'(v_[a-z_]+)'");
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      for (final match in used.allMatches(file.readAsStringSync())) {
        expect(english, contains(match.group(1)), reason: file.path);
      }
    }
  });
}
