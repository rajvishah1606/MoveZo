import 'package:movezo/routes/app_navigator.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utlis/input_validators.dart';
import '../../../routes/app_pages.dart';
import '../../../core/services/api_error_message.dart';

class LoginProvider extends ChangeNotifier {
  final loginInput = TextEditingController();
  final ApiService _apiService = ApiService();

  bool _isLoading = false;
  bool get isLoading => _isLoading;
  bool validationSubmitted = false;
  String? get phoneError => InputValidators.mobileNumber(
    loginInput.text,
    requiredMessage: 'v_mobile'.tr(),
    invalidMessage: 'v_mobile'.tr(),
  );

  /// Login is enabled once ten digits form a valid mobile number.
  bool get canRequestOtp =>
      InputValidators.isValidIndianMobile(loginInput.text);

  String _getLanguageParam(BuildContext context) {
    final languageCode = context.locale.languageCode;
    switch (languageCode) {
      case 'hi':
        return 'hi';
      case 'gu':
        return 'gu';
      case 'en':
      default:
        return 'en';
    }
  }

  Future<void> requestLoginOtp(BuildContext context) async {
    if (_isLoading) return;

    final input = loginInput.text.trim();

    validationSubmitted = true;
    notifyListeners();
    if (phoneError != null) {
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final body = {'phone': "+91$input"};

      final lang = _getLanguageParam(context);

      final endpointWithLang = "${ApiEndpoints.requestOtp}?language=$lang";

      await _apiService.post(endpointWithLang, body);
      if (!context.mounted) return;
      AppNavigator.push(context, Routes.otp, arguments: {'phone': "+91$input"});
      // The OTP route receives the value through arguments; do not retain it
      // in the login form when the user returns to this screen.
      loginInput.clear();
      validationSubmitted = false;
      // } on ApiException catch (e) {
      //
      //   debugPrint(e.message);
      //
      //   ScaffoldMessenger.of(context).showSnackBar(
      //     SnackBar(
      //       content: Text(e.message),
      //     ),
      //   );
      //
      // }

      // Calls POST /api/v2/auth/otp/request
      // await _apiService.post(endpointWithLang, body);
      // final response = await _apiService.post(endpointWithLang, body);
      //
      //
      // // debugPrint('OTP request successful for phone: $body');
      //
      // if (!context.mounted) return;
      //
      // AppNavigator.push(
      //   context,
      //   '/otp',
      //   arguments: {'phone': "+91$input"},
      // );
    } catch (e) {
      if (context.mounted) {
        _showSnackBar(context, userFacingError(e));
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void clearInputs() {
    validationSubmitted = false;
    loginInput.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    loginInput.dispose();
    super.dispose();
  }
}
