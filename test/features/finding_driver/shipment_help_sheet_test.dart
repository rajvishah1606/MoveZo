import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/finding_driver/widgets/shipment_help_sheet.dart';

void main() {
  test('reads the support number from published content', () {
    expect(
      supportPhoneFrom('Email support@movezo.in or call 1800-000-000.'),
      '1800-000-000',
    );
    expect(supportPhoneFrom('Call +91 98765 43210 anytime'), '+91 98765 43210');
    expect(supportPhoneFrom('Open 9 to 5, 7 days'), isNull);
  });

  Future<List<(int, String, String)>> pumpSheet(
    WidgetTester tester, {
    int? tripId = 69,
    String? phone = '1800-000-000',
    Object? failWith,
  }) async {
    tester.view.physicalSize = const Size(402, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final calls = <(int, String, String)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShipmentHelpSheet(
            tripId: tripId,
            loadSupportPhone: () async => phone,
            submitReason:
                ({
                  required int tripId,
                  required String reason,
                  required String description,
                }) async {
                  if (failWith != null) throw failWith;
                  calls.add((tripId, reason, description));
                  return 'TCK-1';
                },
          ),
        ),
      ),
    );
    return calls;
  }

  Finder submit() => find.byKey(const ValueKey('help-submit-reason'));

  testWidgets('shows Submit reason and Call support, no chat', (tester) async {
    await pumpSheet(tester);
    // Tests run without easy_localization, so `.tr()` returns the key.
    expect(find.text('help_chat_support'), findsNothing);
    expect(find.text('help_support_coming_soon'), findsNothing);
    expect(submit(), findsOneWidget);
    expect(find.byKey(const ValueKey('help-call-support')), findsOneWidget);
  });

  testWidgets('Submit reason sends the trip, reason slug and issue', (
    tester,
  ) async {
    final calls = await pumpSheet(tester);
    await tester.tap(submit());
    await tester.pump();
    expect(calls, isEmpty, reason: 'disabled until an issue is chosen');

    await tester.tap(find.byKey(const ValueKey('help-issue-help_issue_fare')));
    await tester.pump();
    await tester.tap(submit());
    await tester.pumpAndSettle();
    expect(calls, [(69, 'incorrect_charges', 'help_issue_fare')]);
  });

  testWidgets('Something else needs details', (tester) async {
    final calls = await pumpSheet(tester);
    await tester.tap(find.byKey(const ValueKey('help-issue-help_issue_other')));
    await tester.pump();
    await tester.tap(submit());
    await tester.pump();
    expect(find.text('help_details_required'), findsOneWidget);
    expect(calls, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('help-details')),
      'Driver asked for extra cash',
    );
    await tester.tap(submit());
    await tester.pumpAndSettle();
    expect(calls, [
      (69, 'other', 'help_issue_other\nDriver asked for extra cash'),
    ]);
  });

  testWidgets('without a trip it explains instead of submitting', (
    tester,
  ) async {
    final calls = await pumpSheet(tester, tripId: null);
    await tester.tap(
      find.byKey(const ValueKey('help-issue-help_issue_driver_not_moving')),
    );
    await tester.pump();
    await tester.tap(submit());
    await tester.pump();
    expect(find.text('help_reason_needs_trip'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('server errors show inline', (tester) async {
    await pumpSheet(tester, failWith: 'Trip not found');
    await tester.tap(find.byKey(const ValueKey('help-issue-help_issue_fare')));
    await tester.pump();
    await tester.tap(submit());
    await tester.pumpAndSettle();
    expect(find.text('Trip not found'), findsOneWidget);
  });

  testWidgets('Call support without a published number explains', (
    tester,
  ) async {
    await pumpSheet(tester, phone: null);
    await tester.tap(find.byKey(const ValueKey('help-call-support')));
    await tester.pumpAndSettle();
    expect(find.text('help_support_phone_unavailable'), findsOneWidget);
  });
}
