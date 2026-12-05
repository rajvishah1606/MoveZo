import 'package:movezo/core/widgets/movezo_logo.dart';
import 'package:movezo/core/widgets/inline_field_validation.dart';
import 'package:movezo/core/widgets/movezo_phone_number_field.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:movezo/core/widgets/auth_switch_prompt.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../routes/app_pages.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../provider/login_provider.dart';
import '../../../core/widgets/legal_consent.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LoginProvider>();

    return Scaffold(
      // backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      backgroundColor: colorbackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: MovezoLayout.pageHorizontalPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 45),
              const Center(child: MovezoLogo()),
              const SizedBox(height: 45),

              Text(
                "login".tr(),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  fontFamily: Fonts.helveticaRegular,
                  color: colorregulartext,
                ),
              ),
              // const SizedBox(height: 3),
              Text(
                "auth_subtitle".tr(),
                style: TextStyle(
                  fontSize: Fonts.sizeRegular,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 20),

              Container(
                decoration: BoxDecoration(
                  color: colorbackgroundForBox,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withValues(alpha: 0.1),
                      // spreadRadius: 1,
                      // blurRadius: 10,
                      //offset: const Offset(0, 3),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ListenableBuilder(
                      listenable: provider.loginInput,
                      builder: (context, child) => InlineFieldValidation(
                        // Ten digits that are not a mobile number say so at
                        // once; Login stays disabled for them.
                        enabled:
                            provider.validationSubmitted ||
                            provider.loginInput.text.length == 10,
                        listenable: provider.loginInput,
                        validator: () => provider.phoneError,
                        child: child!,
                      ),
                      child: MovezoPhoneNumberField(
                        controller: provider.loginInput,
                        hintText: 'v_mobile_label'.tr(),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Login Action trigger
                    ListenableBuilder(
                      listenable: provider.loginInput,
                      builder: (context, _) => Opacity(
                        opacity: provider.isLoading || provider.canRequestOtp
                            ? 1
                            : 0.5,
                        child: SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: primaryGradient,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                              ),
                              onPressed:
                                  provider.isLoading || !provider.canRequestOtp
                                  ? null
                                  : () => provider.requestLoginOtp(context),
                              child: provider.isLoading
                                  ? Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const SizedBox.square(
                                          dimension: 20,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.2,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          'please_wait'.tr(),
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: colorWhite,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          "login".tr(),
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: colorWhite,
                                          ),
                                        ),
                                        const SizedBox(width: 3),
                                        Icon(
                                          Icons.arrow_forward,
                                          color: colorWhite,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Consent under the button (T&C touchpoint: Login).
                    LegalNotice(
                      key: const ValueKey('login-legal-notice'),
                      lead: 'legal_login_notice'.tr(),
                      documents: const [
                        LegalDocument.termsOfService,
                        LegalDocument.privacy,
                      ],
                      tail: '.',
                      fontSize: 12,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),

              // _buildSocialSection(),

              // Redirect Footer Link target -> Standalone SignupScreen
              Padding(
                padding: const EdgeInsets.only(top: 24.0),
                child: Center(
                  child: AuthSwitchPrompt(
                    text: "not_account_SignUp".tr(),
                    onTap: () => AppNavigator.push(context, Routes.signup),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Kept for the planned social-auth rollout.
  // ignore: unused_element
  Widget _buildSocialSection() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                "or".tr(),
                style: TextStyle(
                  color: Color(0xFF605D67),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFamily: Fonts.helveticaBold,
                ),
              ),
            ],
          ),
        ),
        _buildSocialTile("continue_apple", Icons.apple, Colors.black),
        const SizedBox(height: 12),
        _buildSocialTile(
          "continue_google",
          Icons.g_mobiledata,
          const Color(0xFFEA4335),
          isGoogle: true,
        ),
      ],
    );
  }

  Widget _buildSocialTile(
    String labelKey,
    IconData icon,
    Color color, {
    bool isGoogle = false,
  }) {
    return Container(
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        color: colorWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorborder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: isGoogle ? 32 : 22),
          const SizedBox(width: 8),
          Text(
            labelKey.tr(),
            style: const TextStyle(
              fontSize: Fonts.sizeRegular,
              fontWeight: FontWeight.w400,
              fontFamily: Fonts.helveticaRegular,
              color: Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}
