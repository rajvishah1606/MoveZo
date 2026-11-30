import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/dashboard/provider/dashboard_provider.dart';
import 'package:movezo/features/otp/provider/otp_provider.dart';
import 'package:movezo/routes/app_pages.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends ApiService {
  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async => {
    'data': {'accessToken': 'access', 'refreshToken': 'refresh'},
  };
}

void main() {
  testWidgets('OTP login opens the Home tab, not the tab left before logout', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    // Profile tab was selected when the previous session logged out.
    final dashboard = DashboardProvider()..updateIndex(3);
    final otp = OtpProvider(apiService: _FakeApi());
    addTearDown(otp.dispose);
    for (final controller in otp.otpControllers) {
      controller.text = '1';
    }

    late BuildContext otpContext;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: dashboard,
        child: MaterialApp(
          routes: {Routes.dashboard: (_) => const Text('dashboard')},
          home: Builder(
            builder: (context) {
              otpContext = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    await otp.verifyOtpCode(otpContext, phone: '+919876543210');
    await tester.pumpAndSettle();

    expect(find.text('dashboard'), findsOneWidget);
    expect(dashboard.currentIndex, 0);
  });
}
