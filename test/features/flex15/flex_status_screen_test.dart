import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/flex15/model/flex_models.dart';
import 'package:movezo/features/flex15/provider/flex_status_provider.dart';
import 'package:movezo/features/flex15/screens/flex_status_screen.dart';
import 'package:movezo/features/flex15/service/flex_api.dart';
import 'package:movezo/features/flex15/widgets/flex_sheets.dart';

class _Api extends FlexApi {
  _Api(this.data);

  Map<String, dynamic> data;
  var sends = 0;

  @override
  Future<FlexLoadStatus> status(String loadId) async =>
      FlexLoadStatus.fromApi({'data': data});

  @override
  Future<FlexSendNow> sendNow(String loadId) async {
    sends++;
    data = {'flexState': 'SENT_NOW'};
    return const FlexSendNow(paymentRequired: false);
  }
}

/// Without translations, `.tr()` returns the key.
Future<_Api> _pump(WidgetTester tester, Map<String, dynamic> data) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final api = _Api(data);
  final provider = FlexStatusProvider(loadId: '315', api: api);
  addTearDown(provider.dispose);
  await provider.refresh();
  await tester.pumpWidget(
    MaterialApp(
      home: FlexStatusScreen(
        loadId: '315',
        farePaise: 8700,
        provider: provider,
      ),
    ),
  );
  await tester.pump();
  return api;
}

const _payable = {'payablePaise': 8700};

void main() {
  testWidgets('matching shows the countdown, amounts and both actions', (
    tester,
  ) async {
    await _pump(tester, {
      'flexState': 'MATCHING',
      'windowEndsAt': DateTime.now()
          .add(const Duration(minutes: 11))
          .toIso8601String(),
      ..._payable,
    });

    expect(find.byKey(const ValueKey('flex-countdown')), findsOneWidget);
    expect(find.text('flex_finding_match'), findsOneWidget);
    // The normal fare, with no saving offered.
    expect(find.text('₹87'), findsOneWidget);
    expect(find.text('flex_if_matched'), findsNothing);
    expect(find.byKey(const ValueKey('flex-send-now')), findsOneWidget);
    expect(find.byKey(const ValueKey('flex-cancel')), findsOneWidget);
    expect(find.byKey(const ValueKey('flex-view-booking')), findsNothing);
  });

  testWidgets('Send now asks first, then switches the booking', (tester) async {
    final api = await _pump(tester, {'flexState': 'MATCHING', ..._payable});

    await tester.tap(find.byKey(const ValueKey('flex-send-now')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('flex-keep-waiting')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(api.sends, 0);

    await tester.tap(find.byKey(const ValueKey('flex-send-now')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('flex-send-now-confirm')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(api.sends, 1);
    expect(find.text('flex_status_send_now_done'), findsOneWidget);
  });

  testWidgets('matched shows the final amount and no cancel here', (
    tester,
  ) async {
    await _pump(tester, {'flexState': 'MATCHED', ..._payable});

    expect(find.text('flex_matched'), findsOneWidget);
    expect(find.text('₹87'), findsOneWidget);
    expect(find.byKey(const ValueKey('flex-view-booking')), findsOneWidget);
    expect(find.byKey(const ValueKey('flex-send-now')), findsNothing);
    expect(find.byKey(const ValueKey('flex-cancel')), findsNothing);
  });

  testWidgets('no match keeps the normal fare and can be cancelled', (
    tester,
  ) async {
    await _pump(tester, {'flexState': 'UNMATCHED', ..._payable});

    expect(find.text('flex_no_match'), findsOneWidget);
    expect(find.text('₹87'), findsOneWidget);
    expect(find.byKey(const ValueKey('flex-cancel')), findsOneWidget);
    expect(find.byKey(const ValueKey('flex-view-booking')), findsOneWidget);
  });

  testWidgets('the confirm sheet shows what the partner is paid', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showFlexConfirmSheet(
              context,
              fareRupees: 87,
              eligibility: FlexEligibility.fromApi({
                'data': {
                  'eligible': true,
                  // A saving the server may still preview is not offered.
                  'savingsPreview': {'initialPaise': 800},
                },
              }),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('-₹8'), findsNothing);
    // Normal fare and what the partner is paid.
    expect(find.text('₹87'), findsNWidgets(2));
    expect(find.text('flex_pay_direct'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('flex-confirm-book')));
    await tester.tap(find.byKey(const ValueKey('flex-confirm-book')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
