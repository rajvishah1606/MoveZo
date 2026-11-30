import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/office_shifting/provider/dispute_provider.dart';

class _FakeApiService extends ApiService {
  String? url;
  Map<String, String>? body;
  Map<String, List<String>>? fileArrays;
  bool? requiresAuth;

  @override
  Future<dynamic> multipartPost(
    String url, {
    required Map<String, String> fields,
    Map<String, String> files = const {},
    Map<String, List<String>> fileArrays = const {},
    bool requiresAuth = false,
    void Function(int sentBytes, int totalBytes)? onSendProgress,
  }) async {
    this.url = url;
    body = fields;
    this.fileArrays = fileArrays;
    this.requiresAuth = requiresAuth;
    return {'status': true, 'statusCode': 201};
  }
}

void main() {
  test('submits an authenticated trip dispute', () async {
    final api = _FakeApiService();
    final provider = DisputeProvider(apiService: api);
    addTearDown(provider.dispose);

    final success = await provider.submit(
      tripId: 123,
      reason: 'damage_to_goods',
      description: 'Package was damaged on arrival.',
      files: [XFile('/tmp/damage.jpg')],
    );

    expect(success, isTrue);
    expect(api.url, ApiEndpoints.disputes);
    expect(api.requiresAuth, isTrue);
    expect(api.body, {
      'tripId': '123',
      'reason': 'damage_to_goods',
      'description': 'Package was damaged on arrival.',
    });
    expect(api.fileArrays, {
      'files': ['/tmp/damage.jpg'],
    });
  });
}
