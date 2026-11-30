class OtpSessionModel {
  const OtpSessionModel({
    required this.accessToken,
    required this.refreshToken,
  });

  final String accessToken;
  final String refreshToken;

  factory OtpSessionModel.fromResponse(dynamic response) {
    final tokenData = _findTokenData(response);
    if (tokenData == null) {
      throw const FormatException('Authentication tokens are missing');
    }

    final accessToken =
        (tokenData['accessToken'] ?? tokenData['token'])?.toString().trim() ??
        '';
    final refreshToken = tokenData['refreshToken']?.toString().trim() ?? '';
    if (accessToken.isEmpty || refreshToken.isEmpty) {
      throw const FormatException('Authentication tokens are missing');
    }

    return OtpSessionModel(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  static Map<String, dynamic>? _findTokenData(dynamic value) {
    if (value is! Map) return null;
    final map = value.map(
      (key, nestedValue) => MapEntry(key.toString(), nestedValue),
    );
    if (map.containsKey('accessToken') || map.containsKey('token')) return map;
    for (final key in const ['data', 'result', 'session', 'auth']) {
      final nested = _findTokenData(map[key]);
      if (nested != null) return nested;
    }
    return null;
  }
}
