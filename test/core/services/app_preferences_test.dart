import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('clearAll removes session and every persisted app preference', () async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'access-token',
      AppPreferences.refreshTokenKey: 'refresh-token',
      AppPreferences.userKey: '{"id":1}',
      AppPreferences.onboardingKey: true,
      AppPreferences.languageSelectedKey: true,
      'future_cached_value': 'private-data',
    });

    await AppPreferences.clearAll();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getKeys(), isEmpty);
    expect(await AppPreferences.getAccessToken(), isNull);
    expect(await AppPreferences.getRefreshToken(), isNull);
    expect(await AppPreferences.getUser(), isNull);
  });
}
