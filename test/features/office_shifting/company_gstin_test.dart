import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/office_shifting/provider/office_shifting_provider.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_company_details_screen.dart';
import 'package:movezo/features/profile/model/customer_profile_model.dart';
import 'package:movezo/features/profile/provider/profile_provider.dart';
import 'package:provider/provider.dart';

/// Profile GET returns [profile]; GSTIN verify returns [verifyResponse].
class _Api extends ApiService {
  _Api({this.profile = const {}, this.verifyResponse});

  final Map<String, dynamic> profile;
  final dynamic verifyResponse;
  final verifyCalls = <Map<String, dynamic>>[];

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async => {
    'status': true,
    'data': {'name': 'Asha', ...profile},
  };

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    expect(url, ApiEndpoints.verifyCustomerGstin);
    verifyCalls.add(body);
    if (verifyResponse == null) {
      throw ApiException(statusCode: 422, message: 'Invalid GSTIN');
    }
    return verifyResponse;
  }
}

const _gstin = '24ABCDE1234F1Z5';

Map<String, dynamic> _verified(String gstin) => {
  'status': true,
  'data': {
    'gstin': gstin,
    'client_id': 'c1',
    'verification_status': 'verified',
    'gstin_status': 'Active',
    'legal_name': 'Movezo Pvt Ltd',
  },
};

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<(OfficeShiftingProvider, ProfileProvider)> _pump(
  WidgetTester tester,
  _Api api,
) async {
  tester.view.physicalSize = const Size(402, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final office = OfficeShiftingProvider();
  final profile = ProfileProvider(apiService: api);
  addTearDown(office.dispose);
  addTearDown(profile.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: office),
        ChangeNotifierProvider.value(value: profile),
      ],
      child: const MaterialApp(home: OfficeShiftingCompanyDetailsScreen()),
    ),
  );
  await _settle(tester);
  return (office, profile);
}

void main() {
  test('profile reads a saved verified GSTIN and its legal name', () {
    final model = CustomerProfileModel.fromJson({
      'gstin': _gstin,
      'gstVerificationStatus': 'verified',
      'surepassGstinDetails': {'gstin': _gstin, 'legal_name': 'Movezo Pvt Ltd'},
    });
    expect(model.gstinVerified, isTrue);
    expect(model.gstinLegalName, 'Movezo Pvt Ltd');

    // A result saved for another GSTIN, or no status, is not verified.
    expect(
      CustomerProfileModel.fromJson({
        'gstin': _gstin,
        'gstVerificationStatus': 'verified',
        'surepassGstinDetails': {'gstin': '27ABCDE1234F1Z5'},
      }).gstinVerified,
      isFalse,
    );
    expect(
      CustomerProfileModel.fromJson({'gstin': _gstin}).gstinVerified,
      isFalse,
    );
  });

  test('verify-and-save accepts only an active verified result', () async {
    final ok = ProfileProvider(
      apiService: _Api(verifyResponse: _verified(_gstin)),
    );
    addTearDown(ok.dispose);
    final result = await ok.verifyAndSaveGstin('24abcde1234f1z5');
    expect(result.verified, isTrue);
    expect(result.legalName, 'Movezo Pvt Ltd');
    expect(ok.gstin, _gstin);
    expect(ok.isGstinVerified, isTrue);

    final inactive = ProfileProvider(
      apiService: _Api(
        verifyResponse: {
          'status': true,
          'data': {
            'gstin': _gstin,
            'verification_status': 'inactive',
            'gstin_status': 'Cancelled',
          },
        },
      ),
    );
    addTearDown(inactive.dispose);
    expect((await inactive.verifyAndSaveGstin(_gstin)).verified, isFalse);
    expect(inactive.isGstinVerified, isFalse);
  });

  testWidgets('(a) verified GSTIN in Account: greyed, chip, Change, no call', (
    tester,
  ) async {
    final api = _Api(
      profile: {'gstin': _gstin, 'gstVerificationStatus': 'verified'},
    );
    final (office, _) = await _pump(tester, api);

    // Header subtitle (untranslated key in tests) and the stepper bar.
    expect(find.text('office_step_subtitle'), findsOneWidget);
    expect(find.text('office_shifting_subtitle'), findsNothing);
    expect(find.text('office_company_details'), findsOneWidget);

    expect(office.gstinController.text, _gstin);
    expect(office.gstinStatus, OfficeGstinStatus.saved);
    expect(
      find.byKey(const ValueKey('office-gstin-verified-chip')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('office-gstin-change')), findsOneWidget);
    expect(find.byKey(const ValueKey('office-gstin-verify')), findsNothing);
    final field = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey('office-gstin')),
        matching: find.byType(TextField),
      ),
    );
    expect(field.readOnly, isTrue);
    expect(api.verifyCalls, isEmpty);

    await tester.tap(find.byKey(const ValueKey('office-gstin-change')));
    await _settle(tester);
    expect(office.gstinController.text, isEmpty);
    expect(find.byKey(const ValueKey('office-gstin-change')), findsNothing);
  });

  testWidgets('(b) no GSTIN: typing 15 valid characters verifies once', (
    tester,
  ) async {
    final api = _Api(verifyResponse: _verified(_gstin));
    final (office, profile) = await _pump(tester, api);
    expect(office.gstinController.text, isEmpty);
    expect(find.byKey(const ValueKey('office-gstin-verify')), findsNothing);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('office-gstin')),
        matching: find.byType(TextField),
      ),
      _gstin,
    );
    await _settle(tester);

    expect(api.verifyCalls, [
      {'gstin': _gstin},
    ]);
    expect(find.text('office_gstin_verified_as'), findsOneWidget);
    expect(profile.isGstinVerified, isTrue);
    // Business account on, company name from the lookup.
    expect(office.isBusinessAccount, isTrue);
    expect(office.companyNameController.text, 'Movezo Pvt Ltd');
    expect(
      find.byKey(const ValueKey('office-invoice-without-gstin')),
      findsNothing,
    );
    office.setBusinessAccount(false);
    await _settle(tester);
    expect(find.text('office_invoice_without_gstin'), findsOneWidget);
    expect(find.byKey(const ValueKey('office-gstin-verify')), findsNothing);
  });

  testWidgets('(b) failure shows the message and a Verify retry button', (
    tester,
  ) async {
    final api = _Api();
    await _pump(tester, api);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('office-gstin')),
        matching: find.byType(TextField),
      ),
      _gstin,
    );
    await _settle(tester);

    expect(find.text('office_gstin_verify_failed'), findsOneWidget);
    expect(find.byKey(const ValueKey('office-gstin-verify')), findsOneWidget);
    expect(api.verifyCalls, hasLength(1));

    await tester.tap(find.byKey(const ValueKey('office-gstin-verify')));
    await _settle(tester);
    expect(api.verifyCalls, hasLength(2));
    expect(tester.takeException(), isNull);
  });
}
