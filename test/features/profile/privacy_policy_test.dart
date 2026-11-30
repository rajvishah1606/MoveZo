import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/published_content.dart';
import 'package:movezo/core/widgets/legal_consent.dart';
import 'package:movezo/features/profile/screens/legal_information_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api extends ApiService {
  _Api(this.response);
  final dynamic response;
  String? url;
  bool? auth;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    this.url = url;
    auth = requiresAuth;
    return response;
  }
}

const _policy = {
  'id': 12,
  'title': 'Privacy Policy',
  'content': 'Full privacy policy text...',
  'createdAt': '2026-11-16T10:00:00.000Z',
  'updatedAt': '2026-11-16T10:00:00.000Z',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  test('privacyPolicies calls the public list endpoint', () async {
    final api = _Api({
      'data': [
        _policy,
        {'id': 13, 'title': 'Empty', 'content': '  '},
      ],
      'meta': {'total': 2},
    });

    final docs = await PublishedContentApi(apiService: api).privacyPolicies();

    expect(api.url, ApiEndpoints.privacyPolicy);
    expect(api.auth, isFalse);
    expect(docs, hasLength(1));
    expect(docs.single.id, 12);
    expect(docs.single.content, 'Full privacy policy text...');
    expect(docs.single.updatedAt, isNotNull);
  });

  test('termsAndConditions calls the public endpoint', () async {
    final api = _Api({
      'data': [
        {..._policy, 'id': 2, 'title': 'Terms', 'audience': 'customer'},
      ],
      'meta': {'total': 1},
    });

    final docs = await PublishedContentApi(
      apiService: api,
    ).termsAndConditions();

    expect(api.url, ApiEndpoints.termsAndConditions);
    expect(api.auth, isFalse);
    expect(docs.single.title, 'Terms');
  });

  test('the Terms and Privacy links load from the API', () {
    expect(LegalDocument.termsOfService.loader, isNotNull);
    expect(LegalDocument.privacy.loader, isNotNull);
    // Policies load their own document or the Terms that contain them;
    // only home shifting (not in the launch) has no content.
    expect(LegalDocument.refund.loader, isNotNull);
    expect(LegalDocument.prohibitedGoods.loader, isNotNull);
    expect(LegalDocument.homeShiftingTerms.loader, isNull);
  });

  Future<void> pump(
    WidgetTester tester,
    Future<List<PublishedContent>> Function() load,
  ) async {
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: MaterialApp(
          home: LegalInformationScreen(
            titleKey: 'privacy_policy',
            bodyKey: 'privacy_content_pending',
            loadDocuments: load,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the policy text from the API', (tester) async {
    await pump(tester, () async => [PublishedContent.fromJson(_policy)]);
    expect(find.text('Full privacy policy text...'), findsOneWidget);
    expect(find.text('privacy_content_pending'.tr()), findsNothing);
  });

  testWidgets('falls back to the placeholder with Retry on failure', (
    tester,
  ) async {
    var calls = 0;
    await pump(tester, () async {
      calls++;
      if (calls == 1) throw Exception('offline');
      return [PublishedContent.fromJson(_policy)];
    });
    expect(find.text('privacy_content_pending'.tr()), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('legal-retry')));
    await tester.pumpAndSettle();
    expect(find.text('Full privacy policy text...'), findsOneWidget);
  });

  testWidgets('no active policy shows the placeholder without Retry', (
    tester,
  ) async {
    await pump(tester, () async => const []);
    expect(find.text('privacy_content_pending'.tr()), findsOneWidget);
    expect(find.byKey(const ValueKey('legal-retry')), findsNothing);
  });
}
