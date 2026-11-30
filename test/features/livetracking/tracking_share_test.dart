import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/livetracking/model/tracking_share.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('finds the public tracking link in flat and nested payloads', () {
    expect(trackingLinkFrom(null), isNull);
    expect(trackingLinkFrom({'id': 7}), isNull);
    expect(
      trackingLinkFrom({'trackingUrl': 'https://movezo.in/t/abc'}),
      'https://movezo.in/t/abc',
    );
    expect(
      trackingLinkFrom({
        'data': {
          'tracking': {'shareUrl': 'https://movezo.in/t/xyz'},
        },
      }),
      'https://movezo.in/t/xyz',
    );
    expect(trackingLinkFrom({'trackingUrl': '  '}), isNull);
  });

  testWidgets('share text follows CA-24 and never carries addresses', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await tester.runAsync(() async {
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
              home: const SizedBox(),
            ),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    final withLink = trackingShareText(
      orderLabel: 'ORD-458921',
      link: 'https://movezo.in/t/abc',
    );
    final withoutLink = trackingShareText(orderLabel: 'ORD-458921');

    expect(
      withLink,
      'Track my Movezo shipment ORD-458921 live: https://movezo.in/t/abc',
    );
    expect(withoutLink, 'My Movezo shipment ORD-458921 is on the way.');
  });
}
