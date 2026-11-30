import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/support/provider/support_faq_provider.dart';
import 'package:movezo/features/support/screens/support_faq_screen.dart';

class _FaqApi extends ApiService {
  final List<String> requests = [];

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    requests.add(url);
    final search = Uri.parse(url).queryParameters['search'];
    return {
      'data': {
        'items': [
          if (search == null || search == 'track')
            {
              'id': 1,
              'question': 'How do I track my booking?',
              'answer': 'Open My Trips and select the booking.',
              'category': null,
              'sortOrder': 0,
            },
        ],
      },
      'meta': {'total': 1, 'page': 1, 'limit': 20, 'pageCount': 1},
    };
  }
}

void main() {
  testWidgets('loads FAQ API, expands an answer, and sends server search', (
    tester,
  ) async {
    final api = _FaqApi();
    final provider = SupportFaqProvider(apiService: api);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      MaterialApp(home: SupportFaqScreen(provider: provider)),
    );
    await tester.pumpAndSettle();

    expect(api.requests.single, contains('/api/v2/faqs?page=1&limit=20'));
    expect(find.text('How do I track my booking?'), findsOneWidget);
    expect(
      tester
          .widget<AnimatedCrossFade>(find.byType(AnimatedCrossFade))
          .crossFadeState,
      CrossFadeState.showFirst,
    );

    await tester.tap(find.byKey(const ValueKey('faq-1')));
    await tester.pumpAndSettle();
    expect(find.text('Open My Trips and select the booking.'), findsOneWidget);
    expect(
      tester
          .widget<AnimatedCrossFade>(find.byType(AnimatedCrossFade))
          .crossFadeState,
      CrossFadeState.showSecond,
    );

    await tester.enterText(find.byKey(const ValueKey('faq-search')), 'track');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(api.requests.last, contains('search=track'));
  });
}
