import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/push/push_registration_service.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Source implements PushTokenSource {
  _Source(this.value);
  String? value;
  final refreshes = StreamController<String>.broadcast(sync: true);
  Completer<void>? deleting;
  int deletes = 0;

  @override
  Future<String?> token() async => value;

  @override
  Stream<String> get tokenRefreshes => refreshes.stream;

  @override
  Future<void> delete() async {
    deletes++;
    await deleting?.future;
    value = 'fcm-new';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<http.Request> requests;
  late ApiService api;

  setUp(() {
    requests = [];
    api = ApiService(
      client: MockClient((request) async {
        requests.add(request);
        return http.Response(
          '{"data":{}}',
          201,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  });

  test('posts the token and platform for a signed-in customer', () async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'session',
    });
    final service = PushRegistrationService(
      source: _Source('fcm-123'),
      apiService: api,
    );

    expect(await service.register(), isTrue);

    final request = requests.single;
    expect(request.url.toString(), ApiEndpoints.registerDevice);
    expect(request.headers['Authorization'], 'Bearer session');
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    expect(body['token'], 'fcm-123');
    expect(body['platform'], isIn(['android', 'ios', 'web']));
    expect(body['deviceId'], isNotEmpty);
  });

  test('a token reported twice at once is sent once', () async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'session',
    });
    final source = _Source('fcm-123');
    final service = PushRegistrationService(source: source, apiService: api);

    final registration = service.register();
    source.refreshes.add('fcm-123');
    expect(await registration, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(requests, hasLength(1));

    // A later start registers again.
    expect(await service.register(), isTrue);
    expect(requests, hasLength(2));
  });

  test('sends nothing when signed out', () async {
    SharedPreferences.setMockInitialValues({});
    final service = PushRegistrationService(
      source: _Source('fcm-123'),
      apiService: api,
    );
    expect(await service.register(), isFalse);
    expect(requests, isEmpty);
  });

  test('sign-in waits until the old token has been discarded', () async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'next-session',
    });
    final source = _Source('fcm-old')..deleting = Completer<void>();
    final service = PushRegistrationService(source: source, apiService: api);

    final removal = service.unregister();
    final registration = service.register();
    await Future<void>.delayed(Duration.zero);
    expect(requests, isEmpty);

    source.deleting!.complete();
    await removal;
    expect(await registration, isTrue);
    expect(source.deletes, 1);
    final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(body['token'], 'fcm-new');
  });

  test('sends nothing without a Firebase token', () async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'session',
    });
    final service = PushRegistrationService(apiService: api);
    expect(await service.register(), isFalse);
    expect(requests, isEmpty);
  });
}
