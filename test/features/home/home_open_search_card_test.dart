import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/home/widgets/home_open_search_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingApi extends ApiService {
  final posts = <String, Map<String, dynamic>>{};

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    posts[url] = body;
    return {'status': true};
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  Future<void> pump(
    WidgetTester tester, {
    required String? openLoadId,
    ApiService? api,
  }) async {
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
              body: HomeOpenSearchCard(
                apiService: api,
                findOpenSearch: () async => openLoadId,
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
    await tester.pump();
  }

  // The card's spinner never stops, so pumpAndSettle would time out.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // One test per file: EasyLocalization loads only once per test isolate.
  testWidgets('shows the searching booking; back keeps it, confirm cancels', (
    tester,
  ) async {
    final api = _RecordingApi();
    await pump(tester, openLoadId: '183', api: api);

    expect(find.text('Still looking for a driver'), findsOneWidget);
    expect(find.text('Order #183 is searching for a partner.'), findsOneWidget);

    // Go back: nothing is sent and the card stays.
    await tester.tap(find.byKey(const ValueKey('home-open-search-cancel')));
    await settle(tester);
    expect(find.text('Cancel this booking?'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('home-open-search-cancel-back')),
    );
    await settle(tester);
    expect(api.posts, isEmpty);
    expect(find.byKey(const ValueKey('home-open-search')), findsOneWidget);

    // Confirm: POST /loads/183/cancel and the card goes.
    await tester.tap(find.byKey(const ValueKey('home-open-search-cancel')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('home-open-search-cancel-ok')));
    await settle(tester);

    expect(api.posts.keys.single, endsWith('/api/v2/loads/183/cancel'));
    expect(api.posts.values.single['reason'], isNotEmpty);
    expect(find.byKey(const ValueKey('home-open-search')), findsNothing);
    expect(find.text('Booking cancelled'), findsOneWidget);
  });
}
