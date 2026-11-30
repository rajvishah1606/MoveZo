import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../utils/app_logger.dart';
import 'shared_preferences.dart';
import 'auth_session_manager.dart';
import 'auth_token_refresher.dart';

class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  static const Duration requestTimeout = Duration(seconds: 30);
  final http.Client _client;
  final Map<String, String> _headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };
  Future<Map<String, String>> _getHeaders({bool requiresAuth = false}) async {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (requiresAuth) {
      final refreshToken = await AppPreferences.getAccessToken();
      // final prefs = await SharedPreferences.getInstance();
      // final token = prefs.getString('access_token');

      if (refreshToken == null || refreshToken.isEmpty) {
        throw ApiException(
          statusCode: 401,
          message: 'Your session has expired. Please log in again.',
        );
      }

      headers['Authorization'] = 'Bearer $refreshToken';
    }

    return headers;
  }

  Future<dynamic> _processResponse(
    http.Response response, {
    bool handleUnauthorized = false,
  }) async {
    AppLogger.apiResponse(statusCode: response.statusCode, body: response.body);
    final body = _decodeBody(response.body);
    final code = response.statusCode;

    if (code >= 200 && code < 300) {
      // Some endpoints report a failure inside a 2xx envelope.
      if (body is Map && body['status'] == false && body['error'] is Map) {
        throw ApiException(
          statusCode: code,
          message: _apiMessage(body, fallback: _fallbackMessage(code)),
          errorCode: _errorCode(body),
        );
      }
      return body ?? {};
    }

    if (code == 401 && handleUnauthorized) {
      await AuthSessionManager.handleUnauthorized();
    }
    // Every non-2xx status surfaces the server's own message when it sends
    // one, otherwise a readable fallback - never the raw response body.
    throw ApiException(
      statusCode: code,
      message: _apiMessage(body, fallback: _fallbackMessage(code)),
      errorCode: _errorCode(body),
    );
  }

  String? _errorCode(dynamic body) {
    if (body is! Map) return null;
    final error = body['error'];
    return error is Map ? error['code']?.toString() : null;
  }

  dynamic _decodeBody(String raw) {
    if (raw.trim().isEmpty) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      // HTML gateway/proxy error pages are not JSON.
      return null;
    }
  }

  static String _fallbackMessage(int statusCode) => switch (statusCode) {
    400 =>
      'The request could not be processed. Please check the details and try again.',
    401 => 'Your session has expired. Please log in again.',
    403 => 'You do not have permission to perform this action.',
    404 => 'The requested information could not be found.',
    408 => 'The request timed out. Please try again.',
    409 =>
      'This action conflicts with the current state. Please refresh and try again.',
    422 => 'Some details are invalid. Please check and try again.',
    429 => 'Too many requests. Please wait a moment and try again.',
    >= 500 => 'Something went wrong on our side. Please try again shortly.',
    _ => 'Something went wrong. Please try again.',
  };

  String _apiMessage(dynamic body, {required String fallback}) {
    if (body is! Map) return fallback;
    final error = body['error'];
    if (error is String && error.trim().isNotEmpty) return error.trim();
    if (error is Map) {
      final details = error['details'];
      if (details is Map) {
        final validationErrors = details['validationErrors'];
        if (validationErrors is List && validationErrors.isNotEmpty) {
          return validationErrors.first.toString();
        }
      }
      final message = error['message']?.toString().trim();
      if (message != null && message.isNotEmpty) return message;
    }
    final rawMessage = body['message'];
    final message = (rawMessage is List ? rawMessage.firstOrNull : rawMessage)
        ?.toString()
        .trim();
    return message == null || message.isEmpty ? fallback : message;
  }

  // GET Request
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    final headers = await _getHeaders(requiresAuth: requiresAuth);
    AppLogger.apiRequest(method: 'GET', uri: Uri.parse(url), headers: headers);

    final response = await _sendWithRefresh(
      requiresAuth: requiresAuth,
      headers: headers,
      request: (h) => _client.get(Uri.parse(url), headers: h),
    );
    return _processResponse(response, handleUnauthorized: requiresAuth);
  }

  /// GET request for binary responses such as authenticated PDF downloads.
  /// [accept] defaults to PDF; protected images pass `image/*`.
  Future<Uint8List> getBytes(
    String url, {
    bool requiresAuth = false,
    String accept = 'application/pdf',
  }) async {
    final headers = await _getHeaders(requiresAuth: requiresAuth);
    headers['Accept'] = accept;
    final uri = Uri.parse(url);
    AppLogger.apiRequest(method: 'GET', uri: uri, headers: headers);

    final response = await _sendWithRefresh(
      requiresAuth: requiresAuth,
      headers: headers,
      request: (h) => _client.get(uri, headers: h),
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      AppLogger.apiResponse(
        statusCode: response.statusCode,
        body: '<binary response: ${response.bodyBytes.length} bytes>',
      );
      if (response.bodyBytes.isEmpty) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'The downloaded file is empty.',
        );
      }
      return response.bodyBytes;
    }

    await _processResponse(response, handleUnauthorized: requiresAuth);
    throw ApiException(
      statusCode: response.statusCode,
      message: 'Unable to download file.',
    );
  }

  // POST Request
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    final uri = Uri.parse(url);
    final encodedBody = jsonEncode(body);

    // Attach Authorization header if token is provided
    final headers = requiresAuth
        ? await _getHeaders(requiresAuth: true)
        : Map<String, String>.from(_headers);
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    _logRequest('POST', uri, headers, encodedBody);

    try {
      // A caller-supplied token is not ours to refresh.
      final response = await _sendWithRefresh(
        requiresAuth: requiresAuth && (token == null || token.isEmpty),
        headers: headers,
        request: (h) => _client.post(uri, headers: h, body: encodedBody),
      );
      return _processResponse(
        response,
        handleUnauthorized: requiresAuth || token?.isNotEmpty == true,
      );
    } catch (e) {
      AppLogger.debug('HTTP POST Error: $e');
      rethrow;
    }
  }

  /// POST multipart form data, including optional local files.
  Future<dynamic> multipartPost(
    String url, {
    required Map<String, String> fields,
    Map<String, String> files = const {},
    Map<String, List<String>> fileArrays = const {},
    bool requiresAuth = false,
    void Function(int sentBytes, int totalBytes)? onSendProgress,
  }) async {
    final uri = Uri.parse(url);
    final headers = await _getHeaders(requiresAuth: requiresAuth);
    headers.remove('Content-Type');
    AppLogger.apiRequest(
      method: 'POST',
      uri: uri,
      headers: headers,
      body: jsonEncode({
        ...fields,
        if (files.isNotEmpty)
          'files': files.map(
            (field, path) => MapEntry(field, path.split('/').last),
          ),
        if (fileArrays.isNotEmpty)
          'fileArrays': fileArrays.map(
            (field, paths) => MapEntry(
              field,
              paths.map((path) => path.split('/').last).toList(),
            ),
          ),
      }),
    );

    try {
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll(headers)
        ..fields.addAll(fields);
      for (final entry in files.entries) {
        request.files.add(
          await http.MultipartFile.fromPath(
            entry.key,
            entry.value,
            contentType: _imageMediaType(entry.value),
          ),
        );
      }
      for (final entry in fileArrays.entries) {
        for (final path in entry.value) {
          request.files.add(
            await http.MultipartFile.fromPath(
              entry.key,
              path,
              contentType: _imageMediaType(path),
            ),
          );
        }
      }
      final streamed = await _client
          .send(
            onSendProgress == null
                ? request
                : _withSendProgress(request, onSendProgress),
          )
          .timeout(requestTimeout);
      final response = await http.Response.fromStream(streamed);
      return _processResponse(response, handleUnauthorized: requiresAuth);
    } on TimeoutException {
      throw NetworkException(
        'The request timed out. Please check your internet connection.',
      );
    } on http.ClientException {
      throw NetworkException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (error) {
      AppLogger.debug('HTTP multipart POST Error: $error');
      rethrow;
    }
  }

  /// Re-streams a multipart body so callers can observe bytes handed to the
  /// HTTP client (an upload-progress approximation for the `http` package).
  http.StreamedRequest _withSendProgress(
    http.MultipartRequest request,
    void Function(int sentBytes, int totalBytes) onSendProgress,
  ) {
    final total = request.contentLength;
    final body = request.finalize();
    final progressRequest = http.StreamedRequest(request.method, request.url)
      ..headers.addAll(request.headers)
      ..contentLength = total;
    var sent = 0;
    onSendProgress(0, total);
    body.listen(
      (chunk) {
        sent += chunk.length;
        onSendProgress(sent, total);
        progressRequest.sink.add(chunk);
      },
      onError: progressRequest.sink.addError,
      onDone: progressRequest.sink.close,
      cancelOnError: true,
    );
    return progressRequest;
  }

  /// PATCH multipart form data, including optional local files.
  Future<dynamic> multipartPatch(
    String url, {
    required Map<String, String> fields,
    Map<String, String> files = const {},
    bool requiresAuth = false,
  }) async {
    final uri = Uri.parse(url);
    final headers = await _getHeaders(requiresAuth: requiresAuth);
    headers.remove('Content-Type');
    AppLogger.apiRequest(
      method: 'PATCH',
      uri: uri,
      headers: headers,
      body: jsonEncode({
        ...fields,
        if (files.isNotEmpty)
          'files': files.map(
            (field, path) => MapEntry(field, path.split('/').last),
          ),
      }),
    );

    try {
      final request = http.MultipartRequest('PATCH', uri)
        ..headers.addAll(headers)
        ..fields.addAll(fields);
      for (final entry in files.entries) {
        request.files.add(
          await http.MultipartFile.fromPath(
            entry.key,
            entry.value,
            contentType: _imageMediaType(entry.value),
          ),
        );
      }
      final streamed = await _client.send(request).timeout(requestTimeout);
      final response = await http.Response.fromStream(streamed);
      return _processResponse(response, handleUnauthorized: requiresAuth);
    } on TimeoutException {
      throw NetworkException(
        'The request timed out. Please check your internet connection.',
      );
    } on http.ClientException {
      throw NetworkException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (error) {
      AppLogger.debug('HTTP multipart PATCH Error: $error');
      rethrow;
    }
  }

  MediaType _imageMediaType(String path) {
    final extension = path.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => MediaType('image', 'png'),
      'webp' => MediaType('image', 'webp'),
      _ => MediaType('image', 'jpeg'),
    };
  }

  // PATCH Request
  Future<dynamic> patch(
    String url,
    Map<String, dynamic> body, {
    bool requiresAuth = false,
  }) async {
    final uri = Uri.parse(url);
    final encodedBody = jsonEncode(body);
    final headers = await _getHeaders(requiresAuth: requiresAuth);
    _logRequest('PATCH', uri, headers, encodedBody);

    try {
      final response = await _sendWithRefresh(
        requiresAuth: requiresAuth,
        headers: headers,
        request: (h) => _client.patch(uri, headers: h, body: encodedBody),
      );
      return _processResponse(response, handleUnauthorized: requiresAuth);
    } catch (e) {
      AppLogger.debug('HTTP PATCH Error: $e');
      rethrow;
    }
  }

  // DELETE Request
  Future<dynamic> delete(String url, {bool requiresAuth = false}) async {
    final uri = Uri.parse(url);
    final headers = await _getHeaders(requiresAuth: requiresAuth);
    _logRequest('DELETE', uri, headers, null);

    try {
      final response = await _sendWithRefresh(
        requiresAuth: requiresAuth,
        headers: headers,
        request: (h) => _client.delete(uri, headers: h),
      );
      return _processResponse(response, handleUnauthorized: requiresAuth);
    } catch (e) {
      AppLogger.debug('HTTP DELETE Error: $e');
      rethrow;
    }
  }

  void _logRequest(
    String method,
    Uri uri,
    Map<String, String> headers,
    String? body,
  ) {
    AppLogger.apiRequest(
      method: method,
      uri: uri,
      headers: headers,
      body: body,
    );
  }

  /// Sends [request]; when an authenticated call gets 401, swaps the refresh
  /// token for a new access token once and resends with it. Only a failed
  /// refresh reaches [AuthSessionManager.handleUnauthorized]. A 401 is
  /// rejected before the server acts, so resending once cannot duplicate it.
  Future<http.Response> _sendWithRefresh({
    required bool requiresAuth,
    required Map<String, String> headers,
    required Future<http.Response> Function(Map<String, String> headers)
    request,
  }) async {
    final response = await _send(() => request(headers));
    if (!requiresAuth || response.statusCode != 401) return response;
    if (!await AuthTokenRefresher.refresh(client: _client)) return response;
    final accessToken = await AppPreferences.getAccessToken();
    if (accessToken == null || accessToken.isEmpty) return response;
    final retryHeaders = Map<String, String>.from(headers)
      ..['Authorization'] = 'Bearer $accessToken';
    return _send(() => request(retryHeaders));
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(requestTimeout);
    } on TimeoutException {
      throw NetworkException(
        'The request timed out. Please check your internet connection.',
      );
    } on http.ClientException {
      throw NetworkException(
        'No internet connection. Please check your network and try again.',
      );
    }
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final String? errorCode;

  ApiException({
    required this.statusCode,
    required this.message,
    this.errorCode,
  });

  @override
  String toString() => message;
}

class NetworkException extends ApiException {
  NetworkException(String message) : super(statusCode: 0, message: message);
}
