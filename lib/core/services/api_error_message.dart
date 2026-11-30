import 'dart:async';

import 'api_service.dart';

/// Converts any failure from an API call into text that is safe to show to
/// the user.
///
/// * [ApiException] / [NetworkException]: the server's own message (or the
///   readable fallback chosen by [ApiService]).
/// * [FormatException] and plain `Exception('...')`: their message, without
///   the Dart type prefix. These are thrown deliberately by validation and
///   response-parsing code with user-facing text.
/// * Anything else (programming errors such as `TypeError`): a generic message,
///   so internal details never reach the UI.
String userFacingError(
  Object error, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  if (error is ApiException) {
    return error.message.trim().isEmpty ? fallback : error.message.trim();
  }
  if (error is TimeoutException) {
    return 'The request timed out. Please check your internet connection.';
  }
  if (error is FormatException) {
    final message = error.message.trim();
    return message.isEmpty ? fallback : message;
  }
  if (error is Exception) {
    final message = error
        .toString()
        .replaceFirst(RegExp(r'^[A-Za-z]*Exception:\s*'), '')
        .trim();
    return message.isEmpty || message == 'Exception' ? fallback : message;
  }
  return fallback;
}
