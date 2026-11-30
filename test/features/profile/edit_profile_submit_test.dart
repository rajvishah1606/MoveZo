import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/edit profile/screens/edit_profile_screen.dart';
import 'package:movezo/features/profile/provider/profile_provider.dart';
import 'package:provider/provider.dart';

class _Api extends ApiService {
  var saves = 0;

  static const _profile = {
    'data': {
      'name': 'Asha Patel',
      'phone': '+919876543210',
      'email': 'asha@example.com',
    },
  };

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async =>
      _profile;

  @override
  Future<dynamic> patch(
    String url,
    Map<String, dynamic> body, {
    bool requiresAuth = false,
  }) async {
    saves++;
    return _profile;
  }
}

void main() {
  testWidgets('Submit with no changes saves, says so and goes back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Api();
    final profile = ProfileProvider(apiService: api);
    await profile.fetchProfile();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: profile,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const EditProfileScreen(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('submit'));
    await tester.pumpAndSettle();

    expect(api.saves, 1);
    expect(find.byType(EditProfileScreen), findsNothing);
    expect(find.text('profile_updated_successfully'), findsOneWidget);
  });
}
