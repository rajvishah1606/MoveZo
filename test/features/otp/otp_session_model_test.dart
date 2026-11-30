import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/otp/model/otp_session_model.dart';

void main() {
  test('parses tokens from the current double-nested OTP response', () {
    final session = OtpSessionModel.fromResponse({
      'data': {
        'data': {
          'accessToken': 'access-token',
          'refreshToken': 'refresh-token',
        },
      },
    });

    expect(session.accessToken, 'access-token');
    expect(session.refreshToken, 'refresh-token');
  });

  test('supports alternate token response envelopes', () {
    final session = OtpSessionModel.fromResponse({
      'result': {
        'session': {'token': 'access-token', 'refreshToken': 'refresh-token'},
      },
    });

    expect(session.accessToken, 'access-token');
    expect(session.refreshToken, 'refresh-token');
  });

  test('rejects incomplete token responses', () {
    expect(
      () => OtpSessionModel.fromResponse({
        'data': {'accessToken': 'access-only'},
      }),
      throwsFormatException,
    );
  });
}
