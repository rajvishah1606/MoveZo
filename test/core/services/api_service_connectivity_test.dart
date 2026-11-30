import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movezo/core/services/api_service.dart';

void main() {
  test(
    'converts HTTP client connectivity failures to NetworkException',
    () async {
      final service = ApiService(
        client: MockClient((_) async {
          throw http.ClientException('Failed host lookup');
        }),
      );

      expect(
        () => service.get('https://api.movezo.in/health'),
        throwsA(
          isA<NetworkException>()
              .having((error) => error.statusCode, 'statusCode', 0)
              .having(
                (error) => error.message,
                'message',
                contains('No internet connection'),
              ),
        ),
      );
    },
  );
}
