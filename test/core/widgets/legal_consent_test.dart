import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/legal_consent.dart';
import 'package:movezo/features/registration/provider/registration_provider.dart';

void main() {
  testWidgets('consent checkbox reports changes and shows its error', (
    tester,
  ) async {
    var value = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => LegalConsentRow(
              lead: 'I agree to the ',
              documents: const [
                LegalDocument.termsOfService,
                LegalDocument.privacy,
              ],
              value: value,
              onChanged: (v) => setState(() => value = v),
              error: value ? null : 'Please accept',
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('legal-consent-error')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('legal-consent-checkbox')));
    await tester.pump();
    expect(value, isTrue);
    expect(find.byKey(const ValueKey('legal-consent-error')), findsNothing);
  });

  test('signup stays blocked until the terms are accepted', () {
    final provider = RegistrationProvider();
    addTearDown(provider.dispose);
    expect(provider.termsAccepted, isFalse);
    provider.setTermsAccepted(true);
    expect(provider.termsAccepted, isTrue);
    provider.clearInputs();
    expect(provider.termsAccepted, isFalse);
  });
}
