import 'package:movezo/core/widgets/movezo_text_field.dart';
import 'package:movezo/core/widgets/inline_field_validation.dart';
import 'package:movezo/core/widgets/movezo_logo.dart';
import 'package:movezo/core/widgets/movezo_phone_number_field.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:movezo/core/widgets/legal_consent.dart';
import 'package:movezo/core/widgets/auth_switch_prompt.dart';
import 'package:flutter/material.dart';
import '../../../core/utlis/input_validators.dart';
import 'package:movezo/features/registration/provider/registration_provider.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/indian_mobile_formatter.dart';

class RegistrationScreen extends StatelessWidget {
  const RegistrationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RegistrationProvider>();

    return Scaffold(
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
                "signup".tr(),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  fontFamily: Fonts.helveticaRegular,
                  color: colorregulartext,
                ),
              ),
              //const SizedBox(height: 3),
              Text(
                "auth_subtitle".tr(),
                style: TextStyle(
                  fontSize: Fonts.sizeRegular,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 16),

              Container(
                decoration: BoxDecoration(
                  color: colorbackgroundForBox,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      // spreadRadius: 2,
                      // blurRadius: 10,
                      // offset: const Offset(0, 3),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildInputField(
                            "first_name",
                            provider.firstName,
                            provider,
                            keyboardType: TextInputType.name,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildInputField(
                            "last_name",
                            provider.lastName,
                            provider,
                            keyboardType: TextInputType.name,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    InlineFieldValidation(
                      enabled: provider.validationSubmitted,
                      listenable: provider.phone,
                      validator: () => provider.fieldError(provider.phone),
                      child: MovezoPhoneNumberField(
                        controller: provider.phone,
                        hintText: 'phone'.tr(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildInputField(
                      "email_optional",
                      provider.email,
                      provider,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 16),
                    _buildInputField(
                      "referral_code_label",
                      provider.referralCode,
                      provider,
                      capitalization: TextCapitalization.characters,
                    ),
                    const SizedBox(height: 16),
                    LegalConsentRow(
                      lead: 'legal_agree_signup'.tr(),
                      documents: const [
                        LegalDocument.termsOfService,
                        LegalDocument.privacy,
                      ],
                      value: provider.termsAccepted,
                      onChanged: provider.setTermsAccepted,
                      error:
                          provider.validationSubmitted &&
                              !provider.termsAccepted
                          ? 'legal_consent_required'.tr()
                          : null,
                    ),
                    const SizedBox(height: 20),

                    SizedBox(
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
                          onPressed: () => provider.requestSignupOtp(context),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                "signup".tr(),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: colorWhite,
                                ),
                              ),
                              const SizedBox(width: 5),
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
                  ],
                ),
              ),

              // _buildSocialSection(),
              Padding(
                padding: const EdgeInsets.only(top: 15.0, bottom: 20),
                child: Center(
                  child: AuthSwitchPrompt(
                    text: "already_account".tr(),
                    onTap: () => Navigator.pop(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputField(
    String labelKey,
    TextEditingController controller,
    RegistrationProvider provider, {
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return InlineFieldValidation(
      enabled: provider.validationSubmitted,
      listenable: controller,
      validator: () => provider.fieldError(controller),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: colorbackgroundForBox,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: MovezoTextField(
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: capitalization,
          maxLength: keyboardType == TextInputType.phone
              ? 10
              : labelKey.contains('email')
              ? InputValidators.emailMaxLength
              : labelKey.contains('referral')
              ? 20
              : 30,
          inputFormatters: keyboardType == TextInputType.phone
              ? IndianMobileTextFormatter.field
              : null,
          decoration: InputDecoration(
            labelText: labelKey.tr(),
            labelStyle: TextStyle(
              color: colorPlaceHolder,
              fontSize: Fonts.sizeRegular,
            ),
            border: InputBorder.none,
            isDense: true,
            counterText: "",
          ),
        ),
      ),
    );
  }

  // Widget _buildSocialSection() {
  //   return Column(
  //     children: [
  //       Padding(
  //         padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 12),
  //         child: Row(
  //           mainAxisAlignment: MainAxisAlignment.center,
  //           children: [
  //             Text("or".tr(), style: TextStyle(color: Color(0xFF605D67), fontSize: 16,fontWeight: FontWeight.w700)),
  //           ],
  //         ),
  //       ),
  //       _buildSocialTile("continue_apple", Icons.apple, Colors.black),
  //       const SizedBox(height: 12),
  //       _buildSocialTile(
  //         "continue_google",
  //         Icons.g_mobiledata,
  //         const Color(0xFFEA4335),
  //         isGoogle: true,
  //       ),
  //     ],
  //   );
  // }
  //
  // Widget _buildSocialTile(
  //   String labelKey,
  //   IconData icon,
  //   Color color, {
  //   bool isGoogle = false,
  // }) {
  //   return Container(
  //     width: double.infinity,
  //     height: 45,
  //     decoration: BoxDecoration(
  //       color: colorWhite,
  //       borderRadius: BorderRadius.circular(12),
  //       border: Border.all(color: colorborder),
  //     ),
  //     child: Row(
  //       mainAxisAlignment: MainAxisAlignment.center,
  //       children: [
  //         Icon(icon, color: color, size: isGoogle ? 32 : 22),
  //         const SizedBox(width: 8),
  //         Text(
  //           labelKey.tr(),
  //           style: const TextStyle(
  //             fontSize: 14,
  //             fontWeight: FontWeight.w400,
  //             fontFamily: Fonts.helveticaRegular,
  //             color: Colors.black,
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  // }
}
