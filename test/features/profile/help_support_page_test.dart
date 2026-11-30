import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/published_content.dart';
import 'package:movezo/features/profile/screens/legal_information_screen.dart';
import 'package:movezo/features/support/screens/support_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Profile → Help & Support opens the published Help & Support description
/// on its own page; the Support tab no longer shows it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  Widget app(Widget home) => EasyLocalization(
    supportedLocales: const [Locale('en')],
    path: 'assets/translations',
    fallbackLocale: const Locale('en'),
    child: MaterialApp(home: home),
  );

  LegalInformationScreen page(Future<List<PublishedContent>> Function() load) =>
      LegalInformationScreen(
        titleKey: 'help_support',
        bodyKey: 'help_support_content_pending',
        loadDocuments: load,
      );

  testWidgets('shows the published Help & Support description', (tester) async {
    await tester.pumpWidget(
      app(
        page(
          () async => [
            PublishedContent.fromJson({
              'id': 1,
              'title': 'Contact Support',
              'content': 'Email support@movezo.in or call 1800-000-000.',
              'updatedAt': '2026-11-16T10:00:00.000Z',
            }),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Email support@movezo.in or call 1800-000-000.'),
      findsOneWidget,
    );
  });

  testWidgets('falls back to the pending text when nothing is published', (
    tester,
  ) async {
    await tester.pumpWidget(app(page(() async => const [])));
    await tester.pumpAndSettle();
    expect(find.text('help_support_content_pending'), findsOneWidget);
  });

  testWidgets('a failed load shows the fallback with Retry', (tester) async {
    await tester.pumpWidget(app(page(() async => throw Exception('offline'))));
    await tester.pumpAndSettle();
    expect(find.text('help_support_content_pending'), findsOneWidget);
    expect(find.byKey(const ValueKey('legal-retry')), findsOneWidget);
  });

  testWidgets('the Support tab no longer shows the description card', (
    tester,
  ) async {
    await tester.pumpWidget(app(const SupportScreen()));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('support-contact-1')), findsNothing);
    expect(find.textContaining('support@movezo.in'), findsNothing);
  });
}
