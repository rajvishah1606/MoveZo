import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movezo/core/services/api_error_message.dart';
import 'package:movezo/core/services/api_service.dart';

ApiService _serviceReturning(int status, String body) =>
    ApiService(client: MockClient((_) async => http.Response(body, status)));

Future<String> _messageFor(int status, String body) async {
  try {
    await _serviceReturning(status, body).get('https://example.test/x');
  } catch (error) {
    return userFacingError(error);
  }
  fail('Expected the request to fail');
}

void main() {
  test('surfaces the server message for any error status', () async {
    const body =
        '{"status":false,"statusCode":400,"error":{"code":"BAD_REQUEST",'
        '"message":"No active vehicle types are configured for Home Shifting."}}';
    expect(
      await _messageFor(400, body),
      'No active vehicle types are configured for Home Shifting.',
    );
    expect(
      await _messageFor(
        409,
        '{"error":{"message":"Booking already confirmed."}}',
      ),
      'Booking already confirmed.',
    );
    expect(
      await _messageFor(422, '{"message":["pin must be 6 digits"]}'),
      'pin must be 6 digits',
    );
  });

  test('never shows raw bodies for server or non-JSON errors', () async {
    final serverError = await _messageFor(500, '<html>Bad gateway</html>');
    expect(serverError, isNot(contains('<html>')));
    expect(serverError, contains('Something went wrong'));
  });

  test('treats a failed 2xx envelope as an error', () async {
    expect(
      await _messageFor(
        200,
        '{"status":false,"error":{"message":"Slot full."}}',
      ),
      'Slot full.',
    );
  });

  test('hides programming errors behind a generic message', () {
    expect(
      userFacingError(TypeError()),
      'Something went wrong. Please try again.',
    );
    expect(
      userFacingError(const FormatException('Booking ID is missing.')),
      'Booking ID is missing.',
    );
  });
}
