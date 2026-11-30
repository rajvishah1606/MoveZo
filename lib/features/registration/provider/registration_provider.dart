import 'package:easy_localization/easy_localization.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utlis/input_validators.dart';
import '../../../routes/app_pages.dart';
import '../../../core/services/api_error_message.dart';

class RegistrationProvider extends ChangeNotifier {
  final firstName = TextEditingController();
  final lastName = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();

  /// Optional code of the customer who referred this one (Refer & Earn;
  /// 3 successful referrals unlock Flex 15 for the referrer).
  final referralCode = TextEditingController();

  static final _referralCodePattern = RegExp(r'^[A-Za-z0-9]{4,16}$');

  final ApiService _apiService = ApiService();

  bool _isLoading = false;
  bool get isLoading => _isLoading;
  bool validationSubmitted = false;

  /// Terms of Service + Privacy Policy consent (required before signup).
  bool termsAccepted = false;

  void setTermsAccepted(bool value) {
    termsAccepted = value;
    notifyListeners();
  }

  String? fieldError(TextEditingController controller) {
    final value = controller.text.trim();
    if (controller == phone) {
      return InputValidators.mobileNumber(
        value,
        requiredMessage: 'v_mobile'.tr(),
        invalidMessage: 'v_mobile'.tr(),
      );
    }
    // Email is optional: blank is fine, anything entered must be valid.
    if (controller == email) {
      if (value.length > InputValidators.emailMaxLength) {
        return 'invalid_email'.tr();
      }
      return InputValidators.email(
        value,
        optional: true,
        invalidMessage: 'invalid_email'.tr(),
      );
    }
    if (controller == referralCode) {
      if (value.isEmpty) return null;
      return _referralCodePattern.hasMatch(value)
          ? null
          : 'v_referral_code'.tr();
    }
    if (controller == firstName) {
      return InputValidators.personName(value, 'v_first_name'.tr());
    }
    // The server requires a last name, so it cannot be left blank.
    return InputValidators.personName(value, 'v_last_name'.tr(), min: 1);
  }

  Future<void> requestSignupOtp(BuildContext context) async {
    validationSubmitted = true;
    notifyListeners();
    if ([
      firstName,
      lastName,
      phone,
      email,
      referralCode,
    ].any((controller) => fieldError(controller) != null)) {
      return;
    }
    if (!termsAccepted) return;

    _isLoading = true;
    notifyListeners();

    try {
      final body = {
        "firstName": firstName.text.trim(),
        "lastName": lastName.text.trim(),
        //"email": email.text.trim(),
        "phone": "+91${phone.text.trim()}",
      };
      if (email.text.trim().isNotEmpty) {
        body["email"] = email.text.trim();
      }
      final code = referralCode.text.trim().toUpperCase();
      if (code.isNotEmpty) body["referralCode"] = code;

      // Calls POST /api/v2/auth/register
      await _apiService.post(ApiEndpoints.registerCustomer, body);

      if (!context.mounted) return;

      AppNavigator.push(
        context,
        Routes.otp,
        arguments: {'phone': "+91${phone.text.trim()}"},
      );
      firstName.clear();
      lastName.clear();
      phone.clear();
      email.clear();
      referralCode.clear();
      validationSubmitted = false;
      termsAccepted = false;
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
    firstName.clear();
    lastName.clear();
    phone.clear();
    email.clear();
    termsAccepted = false;
    notifyListeners();
  }

  @override
  void dispose() {
    firstName.dispose();
    lastName.dispose();
    phone.dispose();
    email.dispose();
    super.dispose();
  }
}
