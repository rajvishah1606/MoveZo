import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/profile/provider/profile_provider.dart';

class FakeApiService extends ApiService {
  dynamic getResponse;
  dynamic patchResponse;
  Object? getError;
  Object? patchError;
  dynamic multipartPatchResponse;
  Object? multipartPatchError;
  bool? getRequiresAuth;
  bool? patchRequiresAuth;
  String? requestedUrl;
  Map<String, dynamic>? patchBody;
  Map<String, String>? multipartFiles;
  dynamic postResponse = {
    'data': {
      'gstin': '27ABCDE1234F1Z5',
      'verification_status': 'verified',
      'gstin_status': 'Active',
      'legal_name': 'Jane Logistics Pvt Ltd',
    },
  };
  Object? postError;
  final List<String> postedUrls = [];
  Map<String, dynamic>? postBody;

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    postedUrls.add(url);
    postBody = body;
    if (postError != null) throw postError!;
    return postResponse;
  }

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    requestedUrl = url;
    getRequiresAuth = requiresAuth;
    if (getError != null) throw getError!;
    return getResponse;
  }

  @override
  Future<dynamic> patch(
    String url,
    Map<String, dynamic> body, {
    bool requiresAuth = false,
  }) async {
    requestedUrl = url;
    patchBody = body;
    patchRequiresAuth = requiresAuth;
    if (patchError != null) throw patchError!;
    return patchResponse;
  }

  @override
  Future<dynamic> multipartPatch(
    String url, {
    required Map<String, String> fields,
    Map<String, String> files = const {},
    bool requiresAuth = false,
  }) async {
    requestedUrl = url;
    multipartFiles = files;
    patchRequiresAuth = requiresAuth;
    if (multipartPatchError != null) throw multipartPatchError!;
    return multipartPatchResponse;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'fetchProfile loads an authenticated nested customer response',
    () async {
      final api = FakeApiService()
        ..getResponse = {
          'data': {
            'profile': {
              'name': 'Amit Kumar Shah',
              'email': 'amit@example.com',
              'phone': '+919876543210',
              'dob': '30-9-2005',
              'businessName': 'Movezo Logistics',
              'gstin': '27AAACM4112A1Z2',
              'profileImageKey':
                  'users/profile/1/01646f17-b858-4c8f-9845-ca4ad514bd0f.jpg',
            },
          },
        };
      final provider = ProfileProvider(apiService: api);
      addTearDown(provider.dispose);

      await provider.fetchProfile();

      expect(api.requestedUrl, ApiEndpoints.customerProfile);
      expect(api.getRequiresAuth, isTrue);
      expect(provider.hasLoaded, isTrue);
      expect(provider.errorMessage, isNull);
      expect(provider.firstName, 'Amit');
      expect(provider.lastName, 'Kumar Shah');
      expect(provider.email, 'amit@example.com');
      expect(provider.phone, '+919876543210');
      expect(provider.businessName, 'Movezo Logistics');
      expect(
        provider.profileImage,
        'users/profile/1/01646f17-b858-4c8f-9845-ca4ad514bd0f.jpg',
      );
    },
  );

  test('updateProfile sends only Swagger-supported fields with auth', () async {
    final api = FakeApiService()..patchResponse = <String, dynamic>{};
    final provider = ProfileProvider(apiService: api)..initControllers();
    addTearDown(provider.dispose);
    provider.firstNameController.text = 'Jane';
    provider.lastNameController.text = 'Customer';
    provider.emailController.text = 'jane@example.com';
    provider.dobController.text = '03/09/2005';
    provider.businessNameController.text = 'Jane Logistics';
    provider.gstinController.text = '27ABCDE1234F1Z5';

    final success = await provider.updateProfile();

    expect(success, isTrue);
    expect(api.requestedUrl, ApiEndpoints.customerProfile);
    expect(api.patchRequiresAuth, isTrue);
    expect(api.patchBody, {
      'name': 'Jane Customer',
      'email': 'jane@example.com',
      'dob': '3-9-2005',
      'businessName': 'Jane Logistics',
      'gstin': '27ABCDE1234F1Z5',
    });
    expect(api.patchBody, isNot(contains('phone')));
    expect(api.postedUrls, [ApiEndpoints.verifyCustomerGstin]);
    expect(api.postBody, {'gstin': '27ABCDE1234F1Z5'});
    expect(provider.isGstinVerified, isTrue);
    expect(provider.firstName, 'Jane');
    expect(provider.lastName, 'Customer');
    expect(provider.fullName, 'Jane Customer');
  });

  test('updateProfile stops when Surepass does not verify the GSTIN', () async {
    final api = FakeApiService()
      ..patchResponse = <String, dynamic>{}
      ..postResponse = {
        'data': {'verification_status': 'failed'},
      };
    final provider = ProfileProvider(apiService: api)..initControllers();
    addTearDown(provider.dispose);
    provider.firstNameController.text = 'Jane';
    provider.gstinController.text = '27abcde1234f1z5';

    expect(await provider.updateProfile(), isFalse);
    expect(provider.gstinCheckFailed, isTrue);
    expect(api.patchBody, isNull);
    expect(provider.isGstinVerified, isFalse);
    expect(provider.isSaving, isFalse);
  });

  test('updateProfile skips Surepass for an already verified GSTIN', () async {
    final api = FakeApiService()..patchResponse = <String, dynamic>{};
    final provider = ProfileProvider(apiService: api)..initControllers();
    addTearDown(provider.dispose);
    await provider.verifyAndSaveGstin('27ABCDE1234F1Z5');
    api.postedUrls.clear();
    provider.firstNameController.text = 'Jane';

    expect(await provider.updateProfile(), isTrue);
    expect(api.postedUrls, isEmpty);
    expect(provider.isGstinVerified, isTrue);
  });

  test('updateProfile without a GSTIN does not call Surepass', () async {
    final api = FakeApiService()..patchResponse = <String, dynamic>{};
    final provider = ProfileProvider(apiService: api)..initControllers();
    addTearDown(provider.dispose);
    provider.firstNameController.text = 'Jane';

    expect(await provider.updateProfile(), isTrue);
    expect(api.postedUrls, isEmpty);
  });

  test('verifyAndSaveGstin posts to the Surepass endpoint', () async {
    final api = FakeApiService();
    final provider = ProfileProvider(apiService: api);
    addTearDown(provider.dispose);

    final result = await provider.verifyAndSaveGstin(' 27abcde1234f1z5 ');

    expect(result.verified, isTrue);
    expect(result.legalName, 'Jane Logistics Pvt Ltd');
    expect(api.postedUrls, [ApiEndpoints.verifyCustomerGstin]);
    expect(api.postBody, {'gstin': '27ABCDE1234F1Z5'});
    expect(provider.gstin, '27ABCDE1234F1Z5');
    expect(provider.isGstinVerified, isTrue);
    expect(provider.isSavingGstin, isFalse);
  });

  test('verifyAndSaveGstin rejects an inactive GSTIN', () async {
    final api = FakeApiService()
      ..postResponse = {
        'data': {
          'gstin': '27ABCDE1234F1Z5',
          'verification_status': 'verified',
          'gstin_status': 'Cancelled',
        },
      };
    final provider = ProfileProvider(apiService: api);
    addTearDown(provider.dispose);

    final result = await provider.verifyAndSaveGstin('27ABCDE1234F1Z5');

    expect(result.verified, isFalse);
    expect(provider.isGstinVerified, isFalse);
    expect(provider.isSavingGstin, isFalse);
  });

  test('updateProfile exposes readable API errors', () async {
    final api = FakeApiService()
      ..patchError = ApiException(statusCode: 400, message: 'Invalid GSTIN');
    final provider = ProfileProvider(apiService: api)..initControllers();
    addTearDown(provider.dispose);

    expect(await provider.updateProfile(), isFalse);
    expect(provider.errorMessage, 'Invalid GSTIN');
    expect(provider.isSaving, isFalse);
  });

  test('empty API GSTIN remains in the not-added state', () async {
    final api = FakeApiService()
      ..getResponse = {
        'data': {'fullName': 'Customer', 'gstin': ''},
      };
    final provider = ProfileProvider(apiService: api);
    addTearDown(provider.dispose);

    await provider.fetchProfile();

    expect(provider.gstin, isEmpty);
  });

  test(
    'null optional profile fields remain blank in edit controllers',
    () async {
      final api = FakeApiService()
        ..getResponse = {
          'data': {
            'fullName': 'Rajvi Shah',
            'email': 'rajvi@gmail.com',
            'phone': '+919876543210',
            'dob': null,
            'businessName': null,
          },
        };
      final provider = ProfileProvider(apiService: api);
      addTearDown(provider.dispose);

      await provider.fetchProfile();

      expect(provider.dob, isEmpty);
      expect(provider.businessName, isEmpty);
      expect(provider.dobController.text, isEmpty);
      expect(provider.businessNameController.text, isEmpty);
    },
  );

  test('updateGstin sends only normalized GSTIN with auth', () async {
    final api = FakeApiService()..patchResponse = <String, dynamic>{};
    final provider = ProfileProvider(apiService: api);
    addTearDown(provider.dispose);

    final success = await provider.updateGstin(' 24abcde1234f1z5 ');

    expect(success, isTrue);
    expect(api.requestedUrl, ApiEndpoints.customerProfile);
    expect(api.patchRequiresAuth, isTrue);
    expect(api.patchBody, {'gstin': '24ABCDE1234F1Z5'});
    expect(provider.gstin, '24ABCDE1234F1Z5');
    expect(provider.isSavingGstin, isFalse);
  });

  test('fetch failure preserves the existing profile UI state', () async {
    final api = FakeApiService()
      ..getError = ApiException(statusCode: 401, message: 'Unauthorized');
    final provider = ProfileProvider(apiService: api);
    addTearDown(provider.dispose);

    await provider.fetchProfile();

    expect(provider.hasLoaded, isFalse);
    expect(provider.errorMessage, 'Unauthorized');
    expect(provider.firstName, isEmpty);
    expect(provider.businessName, isEmpty);
  });

  test('uploadProfileImage sends authenticated multipart PATCH', () async {
    final api = FakeApiService()
      ..multipartPatchResponse = {
        'data': {'profileImageKey': 'users/42/new-profile.jpg'},
      };
    final provider = ProfileProvider(apiService: api);
    addTearDown(provider.dispose);

    final success = await provider.uploadProfileImage('/tmp/avatar.jpg');

    expect(success, isTrue);
    expect(api.requestedUrl, ApiEndpoints.customerProfileImage);
    expect(api.patchRequiresAuth, isTrue);
    expect(api.multipartFiles, {'file': '/tmp/avatar.jpg'});
    expect(provider.profileImage, 'users/42/new-profile.jpg');
    expect(provider.fullName, isEmpty);
    expect(provider.isUploadingImage, isFalse);
  });

  group('receiver details prefill', () {
    Map<String, dynamic> profile(String phone) => {
      'data': {
        'profile': {'name': 'Amit Kumar Shah', 'phone': phone},
      },
    };

    test('fills empty receiver fields with name and 10-digit mobile', () async {
      final api = FakeApiService()..getResponse = profile('+91 98765-43210');
      final provider = ProfileProvider(apiService: api);
      addTearDown(provider.dispose);
      final name = TextEditingController();
      final phone = TextEditingController();
      addTearDown(name.dispose);
      addTearDown(phone.dispose);

      // Placeholder profile values must never reach the receiver form.
      provider.fillReceiverDetails(name, phone);
      expect(name.text, isEmpty);
      expect(phone.text, isEmpty);

      await provider.fetchProfile();
      expect(provider.localMobileNumber, '9876543210');
      provider.fillReceiverDetails(name, phone);
      expect(name.text, 'Amit Kumar Shah');
      expect(phone.text, '9876543210');
    });

    test('keeps text the user already typed', () async {
      final api = FakeApiService()..getResponse = profile('9876543210');
      final provider = ProfileProvider(apiService: api);
      addTearDown(provider.dispose);
      await provider.fetchProfile();
      final name = TextEditingController(text: 'Kunal');
      final phone = TextEditingController(text: '9123456780');
      addTearDown(name.dispose);
      addTearDown(phone.dispose);

      provider.fillReceiverDetails(name, phone);
      expect(name.text, 'Kunal');
      expect(phone.text, '9123456780');
    });

    test('a second caller waits for the load already in flight', () async {
      final gate = Completer<dynamic>();
      final api = _GatedApiService(gate.future);
      final provider = ProfileProvider(apiService: api);
      addTearDown(provider.dispose);

      final first = provider.fetchProfile();
      var secondDone = false;
      final second = provider.fetchProfile().then((_) => secondDone = true);
      await Future<void>.delayed(Duration.zero);
      expect(secondDone, isFalse);

      gate.complete(profile('9876543210'));
      await Future.wait([first, second]);
      expect(provider.hasLoaded, isTrue);
      expect(api.calls, 1);
    });
  });
}

class _GatedApiService extends FakeApiService {
  _GatedApiService(this.response);

  final Future<dynamic> response;
  int calls = 0;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) {
    calls++;
    return response;
  }
}
