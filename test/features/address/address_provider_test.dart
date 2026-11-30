import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/address/model/address_listmodel.dart';
import 'package:movezo/features/address/provider/address_provider.dart';

class FakeAddressApiService extends ApiService {
  dynamic getResponse;
  dynamic postResponse;
  dynamic patchResponse;
  dynamic deleteResponse;
  String? lastUrl;
  Map<String, dynamic>? lastBody;
  bool? requiresAuth;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    lastUrl = url;
    this.requiresAuth = requiresAuth;
    return getResponse;
  }

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    lastUrl = url;
    lastBody = body;
    this.requiresAuth = requiresAuth;
    return postResponse;
  }

  @override
  Future<dynamic> patch(
    String url,
    Map<String, dynamic> body, {
    bool requiresAuth = false,
  }) async {
    lastUrl = url;
    lastBody = body;
    this.requiresAuth = requiresAuth;
    return patchResponse;
  }

  @override
  Future<dynamic> delete(String url, {bool requiresAuth = false}) async {
    lastUrl = url;
    this.requiresAuth = requiresAuth;
    return deleteResponse;
  }
}

const address = AddressModel(
  id: '2',
  type: AddressType.office,
  line1: 'B-204, Work Tower',
  line2: 'Gate 2',
  city: 'Mumbai',
  state: 'Maharashtra',
  postalCode: '400001',
  isDefault: true,
);

const swaggerAddress = AddressModel(
  id: '',
  type: AddressType.home,
  label: 'home',
  houseApartmentShop: 'A-101',
  society: 'Green Park Society',
  fullAddress: 'Near Central Mall, Andheri East',
  line1: 'A-101, Green Park',
  line2: 'Near metro station',
  city: 'Mumbai',
  state: 'Maharashtra',
  postalCode: '400001',
  country: 'India',
  latitude: 19.076,
  longitude: 72.8777,
);

void main() {
  test('fetches authenticated addresses from nested response', () async {
    final api = FakeAddressApiService()
      ..getResponse = {
        'data': {
          'addresses': [
            {
              'id': '2',
              ...address.toApiJson(),
              'customerName': 'Jayesh Chandnani',
              'customerPhone': '7283818392',
            },
          ],
        },
      };
    final provider = AddressProvider(apiService: api);

    expect(await provider.fetchAddresses(), isTrue);
    expect(api.lastUrl, ApiEndpoints.customerAddresses);
    expect(api.requiresAuth, isTrue);
    expect(provider.savedAddresses.single.line1, address.line1);
    expect(provider.savedAddresses.single.name, 'Jayesh Chandnani');
    expect(provider.savedAddresses.single.phone, '7283818392');
    expect(provider.addressCount, 1);
  });

  test('adds address with exact Swagger payload and auth', () async {
    final api = FakeAddressApiService()
      ..postResponse = {
        'data': {'id': '2', ...address.toApiJson()},
      };
    final provider = AddressProvider(apiService: api);

    expect(await provider.addAddress(address), isTrue);
    expect(api.lastUrl, ApiEndpoints.customerAddresses);
    expect(api.requiresAuth, isTrue);
    expect(api.lastBody, address.toApiJson());
    expect(provider.savedAddresses.single.id, '2');
  });

  test('serializes every customer address API parameter independently', () {
    expect(swaggerAddress.toApiJson(), {
      'houseApartmentShop': 'A-101',
      'society': 'Green Park Society',
      'address': 'Near Central Mall, Andheri East',
      'pincode': '400001',
      'label': 'home',
      'line1': 'A-101, Green Park',
      'line2': 'Near metro station',
      'city': 'Mumbai',
      'state': 'Maharashtra',
      'postalCode': '400001',
      'country': 'India',
      'latitude': 19.076,
      'longitude': 72.8777,
      'isDefault': false,
    });
  });

  test('updates and deletes an address by id', () async {
    final api = FakeAddressApiService()
      ..getResponse = {
        'addresses': [
          {'id': '2', ...address.toApiJson()},
        ],
      }
      ..patchResponse = {
        'data': {'id': '2', ...address.toApiJson(), 'city': 'Pune'},
      }
      ..deleteResponse = <String, dynamic>{};
    final provider = AddressProvider(apiService: api);
    await provider.fetchAddresses();

    expect(await provider.updateAddress(address), isTrue);
    expect(api.lastUrl, ApiEndpoints.customerAddress('2'));
    expect(api.requiresAuth, isTrue);
    expect(provider.savedAddresses.single.city, 'Pune');

    expect(await provider.deleteAddress('2'), isTrue);
    expect(api.lastUrl, ApiEndpoints.customerAddress('2'));
    expect(provider.savedAddresses, isEmpty);
    expect(provider.addressCount, 0);
  });

  test('keeps only the newly selected address as default', () async {
    final secondAddress = AddressModel(
      id: '3',
      type: AddressType.home,
      label: 'home',
      line1: 'A-101',
      line2: 'Green Park',
      city: 'Mumbai',
      state: 'Maharashtra',
      postalCode: '400001',
      isDefault: true,
    );
    final api = FakeAddressApiService()
      ..getResponse = {
        'addresses': [
          {'id': '2', ...address.toApiJson()},
          {'id': '3', ...secondAddress.toApiJson()},
        ],
      }
      ..patchResponse = {
        'data': {'id': '3', ...secondAddress.toApiJson()},
      };
    final provider = AddressProvider(apiService: api);

    await provider.fetchAddresses();
    expect(
      provider.savedAddresses.where((item) => item.isDefault),
      hasLength(1),
    );

    expect(await provider.updateAddress(secondAddress), isTrue);
    expect(
      provider.savedAddresses.singleWhere((item) => item.id == '2').isDefault,
      isFalse,
    );
    expect(
      provider.savedAddresses.singleWhere((item) => item.id == '3').isDefault,
      isTrue,
    );
  });
}
