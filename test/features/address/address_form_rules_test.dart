import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/utlis/input_validators.dart';
import 'package:movezo/core/utlis/upper_case_formatter.dart';
import 'package:movezo/features/address/model/address_listmodel.dart';
import 'package:movezo/features/address/provider/address_provider.dart';
import 'package:movezo/features/address/widgets/address_form_screen.dart';
import 'package:movezo/features/pickup_location/screens/FullScreenMapPicker.dart';
import 'package:provider/provider.dart';
import 'package:movezo/core/services/api_service.dart';

class _Api extends ApiService {
  int posts = 0;

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    posts++;
    return {
      'data': {'id': '$posts', ...body},
    };
  }
}

class _Copies extends ApiService {
  final deleted = <String>[];

  @override
  Future<dynamic> delete(String url, {bool requiresAuth = false}) async {
    deleted.add(url.split('/').last);
    return {'status': true};
  }

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async => {
    'data': [
      {'id': '1', ..._saved.toApiJson()},
      {'id': '2', ..._saved.toApiJson()},
    ],
  };
}

const _saved = AddressModel(
  id: '',
  type: AddressType.home,
  label: 'home',
  line1: 'A-1',
  line2: 'Green Park',
  city: 'Ahmedabad',
  state: 'Gujarat',
  postalCode: '380015',
);

void main() {
  test('ten identical digits are not a mobile number', () {
    expect(InputValidators.isValidIndianMobile('9999999999'), isFalse);
    expect(InputValidators.isValidIndianMobile('9876543210'), isTrue);
  });

  test('GSTIN typing is upper-cased', () {
    const formatter = UpperCaseTextFormatter();
    final value = formatter.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(text: '24aavcm1938p1zn'),
    );
    expect(value.text, '24AAVCM1938P1ZN');
  });

  test('the same address is saved only once', () async {
    final api = _Api();
    final provider = AddressProvider(apiService: api);
    addTearDown(provider.dispose);
    expect(await provider.addAddress(_saved), isTrue);
    expect(provider.isAlreadySaved(_saved), isTrue);
    expect(await provider.addAddress(_saved), isTrue);
    expect(api.posts, 1);
  });

  test('the picker lists copies saved earlier once', () async {
    final provider = AddressProvider(apiService: _Copies());
    addTearDown(provider.dispose);
    await provider.fetchAddresses();
    expect(provider.savedAddresses, hasLength(2));
    expect(provider.distinctAddresses.single.id, '1');
  });

  test('deleting an address also deletes its copies', () async {
    final api = _Copies();
    final provider = AddressProvider(apiService: api);
    addTearDown(provider.dispose);
    await provider.fetchAddresses();
    expect(
      await provider.deleteAddressAndCopies(provider.distinctAddresses.single),
      isTrue,
    );
    expect(api.deleted, ['2', '1']);
    expect(provider.savedAddresses, isEmpty);
  });

  testWidgets('a new address needs a map pin, a matching pincode and a label', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Api();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AddressProvider(apiService: api),
        child: MaterialApp(
          home: AddressFormScreen(
            pickPin: (_, _) async => const PickedLocation(
              latitude: 23.2,
              longitude: 72.6,
              address: 'Infocity, Gandhinagar',
              pincode: '382007',
              city: 'Gandhinagar',
              state: 'Gujarat',
            ),
          ),
        ),
      ),
    );
    final fields = find.byType(TextFormField);
    // Society, name and mobile; the pin fills the rest.
    await tester.enterText(fields.at(1), 'Green Park');
    await tester.enterText(fields.at(6), 'Asha');
    await tester.enterText(fields.at(7), '9876543210');
    await tester.pump();
    await tester.tap(find.text('submit'));
    await tester.pump();
    expect(find.text('v_address_pin'), findsOneWidget);
    expect(find.text('v_address_label'), findsOneWidget);
    expect(api.posts, 0);

    await tester.tap(find.byKey(const ValueKey('address-pin')));
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(5), '400001');
    await tester.tap(find.text('type_office'));
    await tester.tap(find.text('submit'));
    await tester.pump();
    expect(find.text('v_pincode_pin'), findsOneWidget);
    expect(api.posts, 0);

    await tester.enterText(fields.at(5), '382007');
    await tester.tap(find.text('submit'));
    await tester.pumpAndSettle();
    expect(api.posts, 1);
  });
}
