import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/address/model/recent_address_model.dart';
import 'package:movezo/features/address/provider/recent_address_provider.dart';

class FakeRecentApiService extends ApiService {
  dynamic getResponse;
  dynamic postResponse = <String, dynamic>{};
  dynamic deleteResponse = <String, dynamic>{};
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
  Future<dynamic> delete(String url, {bool requiresAuth = false}) async {
    lastUrl = url;
    this.requiresAuth = requiresAuth;
    return deleteResponse;
  }
}

const recent = RecentAddressModel(
  id: '12',
  type: RecentAddressType.pickup,
  address: 'Navrangpura, Ahmedabad, Gujarat 380009',
  pincode: '380009',
  city: 'Ahmedabad',
  state: 'Gujarat',
  latitude: 23.035,
  longitude: 72.561,
  placeId: 'place-12',
);

void main() {
  test('parses optional identity fields used by recent cards', () {
    final model = RecentAddressModel.fromJson({
      'id': '12',
      ...recent.toApiJson(),
      'label': 'home',
      'customerName': 'Jayesh Chandnani',
      'customerPhone': '7283818392',
    });

    expect(model.label, 'home');
    expect(model.name, 'Jayesh Chandnani');
    expect(model.phone, '7283818392');
  });

  test('loads latest five pickup addresses with authentication', () async {
    final api = FakeRecentApiService()
      ..getResponse = {
        'data': {
          'items': [
            {'id': '12', ...recent.toApiJson()},
          ],
        },
      };
    final provider = RecentAddressProvider(apiService: api);

    expect(await provider.fetch(type: RecentAddressType.pickup), isTrue);
    expect(api.requiresAuth, isTrue);
    expect(api.lastUrl, contains('limit=5'));
    expect(api.lastUrl, contains('type=pickup'));
    expect(provider.addresses.single.id, '12');
  });

  test('records selected address with exact Swagger payload', () async {
    final api = FakeRecentApiService()
      ..getResponse = {
        'items': [
          {'id': '12', ...recent.toApiJson()},
        ],
      };
    final provider = RecentAddressProvider(apiService: api);

    expect(await provider.record(recent), isTrue);
    expect(api.lastBody, recent.toApiJson());
    expect(api.requiresAuth, isTrue);
    expect(provider.addresses.single.address, recent.address);
  });

  test('removes one and clears typed recent history', () async {
    final api = FakeRecentApiService()
      ..getResponse = {
        'items': [
          {'id': '12', ...recent.toApiJson()},
        ],
      };
    final provider = RecentAddressProvider(apiService: api);
    await provider.fetch(type: RecentAddressType.pickup);

    expect(await provider.remove('12'), isTrue);
    expect(api.lastUrl, ApiEndpoints.recentAddress('12'));
    expect(provider.addresses, isEmpty);

    expect(await provider.clear(type: RecentAddressType.pickup), isTrue);
    expect(api.lastUrl, contains('type=pickup'));
  });
}
