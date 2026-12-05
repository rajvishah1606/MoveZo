import 'package:movezo/core/widgets/inline_field_validation.dart';
import 'package:movezo/core/widgets/movezo_logo.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../routes/app_navigator.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utils/phone_mask.dart';
import '../provider/otp_provider.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  bool _countdownStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_countdownStarted) return;
    _countdownStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final phone =
          (ModalRoute.of(context)?.settings.arguments
                  as Map<String, dynamic>?)?['phone']
              as String?;
      context.read<OtpProvider>()
        ..loadLock(phone)
        ..clearInputs()
        ..startResendCountdown();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OtpProvider>();

    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final String? phone = args?['phone'];
    final String? email = args?['email'];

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
              const SizedBox(height: 12),
              // Back to the previous screen (Login or Sign up), e.g. to fix a
              // wrong number.
              CommonAppBarButton.back(
                key: const ValueKey('otp-back'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onTap: () => AppNavigator.pop(context),
              ),
              const SizedBox(height: 26),
              const Center(child: MovezoLogo()),
              const SizedBox(height: 50),
              Text(
                "enter_otp".tr(),
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  fontFamily: Fonts.helveticaRegular,
                  color: colorregulartext,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "otp_subtitle".tr(),
                style: TextStyle(
                  fontSize: Fonts.sizeRegular,
                  color: Colors.grey[600],
                  height: 1.4,
                ),
              ),
              Text(
                maskPhone(phone),
                key: const ValueKey('otp-masked-phone'),
                style: TextStyle(
                  fontSize: Fonts.sizeRegular,
                  color: Colors.grey[600],
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 32),
              if (provider.isLocked) ...[
                Container(
                  key: const ValueKey('otp-locked-message'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'otp_locked_message'.tr(
                      args: [
                        '${OtpProvider.maxWrongAttempts}',
                        provider.lockRemainingLabel,
                      ],
                    ),
                    style: TextStyle(
                      color: Colors.red.shade700,
                      fontSize: Fonts.sizeRegular,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 5-Digit Form Input Block Row
              InlineFieldValidation(
                enabled: provider.validationSubmitted,
                listenable: Listenable.merge(provider.otpControllers),
                validator: () => provider.otpError,
                child: Stack(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(OtpProvider.otpLength, (index) {
                        final active =
                            provider.otpInputFocus.hasFocus &&
                            provider.activeBox == index;
                        return Container(
                          width: 56,
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active
                                ? colorPrimary.withValues(alpha: 0.08)
                                : colorWhite,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: active
                                  ? colorPrimary
                                  : Colors.grey.shade300,
                              width: active ? 2 : 1,
                            ),
                          ),
                          child: Text(
                            provider.otpControllers[index].text,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              height: 1.0,
                            ),
                          ),
                        );
                      }),
                    ),
                    // Invisible field on top: receives typing, paste and
                    // Backspace for all five boxes.
                    Positioned.fill(
                      child: TextField(
                        key: const ValueKey('otp-input'),
                        controller: provider.otpInput,
                        focusNode: provider.otpInputFocus,
                        autofocus: true,
                        enabled: !provider.isLocked,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        enableInteractiveSelection: false,
                        showCursor: false,
                        maxLength: OtpProvider.otpLength,
                        style: const TextStyle(
                          color: Colors.transparent,
                          fontSize: 1,
                        ),
                        decoration: const InputDecoration(
                          counterText: '',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          fillColor: Colors.transparent,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: provider.onOtpInputChanged,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Action Button
              Container(
                width: double.infinity,
                height: 54,
                // Faded while Verify is disabled.
                foregroundDecoration:
                    provider.isLoading ||
                        provider.isComplete && !provider.isLocked
                    ? null
                    : BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                      ),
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
                        provider.isLoading ||
                            !provider.isComplete ||
                            provider.isLocked
                        ? null
                        : () {
                            provider.verifyOtpCode(
                              context,
                              phone: phone,
                              email: email,
                            );
                          },
                    child: provider.isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                "verify_otp".tr(),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: colorWhite,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.arrow_forward,
                                color: colorWhite,
                                size: 18,
                              ),
                            ],
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "resend_otp".tr(),
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: Fonts.sizeRegular,
                    ),
                  ),
                  TextButton(
                    onPressed: provider.canResend
                        ? () => provider.resendOtp(context, phone: phone)
                        : null,
                    child: provider.isResending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            provider.canResend
                                ? "send_again".tr()
                                : provider.resendLimitReached
                                ? 'v_resend_limit'.tr()
                                : '${"resend_in".tr()} ${provider.resendTimerLabel}',
                            style: TextStyle(
                              color: provider.canResend
                                  ? colorPrimary
                                  : Colors.grey.shade500,
                              fontWeight: FontWeight.bold,
                              fontSize: Fonts.sizeBold,
                            ),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
