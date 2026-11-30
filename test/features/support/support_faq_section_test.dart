import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/support/model/support_catalog.dart';
import 'package:movezo/features/support/model/support_faq.dart';
import 'package:movezo/features/support/provider/support_faq_provider.dart';
import 'package:movezo/features/support/widgets/support_faq_section.dart';

class _Api extends ApiService {
  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async => {
    'data': {
      'items': [
        {
          'id': 1,
          'question': 'Q one?',
          'answer': 'A one',
          'category': 'Bookings & Orders',
        },
        {
          'id': 2,
          'question': 'Q two?',
          'answer': 'A two',
          'category': 'payment_wallet',
        },
      ],
    },
    'meta': {'pageCount': 1},
  };
}

void main() {
  test('FAQs are filtered to the category, else all are shown', () {
    const faqs = [
      SupportFaq(
        id: 1,
        question: 'a',
        answer: 'x',
        category: 'Bookings & Orders',
      ),
      SupportFaq(id: 2, question: 'b', answer: 'y', category: 'payment_wallet'),
    ];
    final bookings = supportCategories.firstWhere((c) => c.id == 'bookings');
    final other = supportCategories.firstWhere((c) => c.id == 'other');
    expect(faqsForCategory(faqs, bookings).map((f) => f.id), [1]);
    expect(faqsForCategory(faqs, other).map((f) => f.id), [1, 2]);
  });

  testWidgets('accordion opens and closes answers; several can be open', (
    tester,
  ) async {
    final category = supportCategories.firstWhere((c) => c.id == 'other');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SupportFaqSection(
              category: category,
              provider: SupportFaqProvider(apiService: _Api()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('support-faq-section')), findsOneWidget);
    expect(find.byKey(const ValueKey('support-faq-answer-1')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('support-faq-1')));
    await tester.tap(find.byKey(const ValueKey('support-faq-2')));
    await tester.pump();
    expect(find.byKey(const ValueKey('support-faq-answer-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('support-faq-answer-2')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('support-faq-1')));
    await tester.pump();
    expect(find.byKey(const ValueKey('support-faq-answer-1')), findsNothing);
  });
}
