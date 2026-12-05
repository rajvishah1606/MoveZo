import '../../../core/widgets/movezo_info_button.dart';
import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/layout_constants.dart';
import '../../../core/utils/phone_mask.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../core/widgets/otp_boxes_input.dart';
import '../../../routes/app_navigator.dart';
import '../../otp/provider/otp_provider.dart';
import '../provider/delete_account_provider.dart';
import 'account_data_summary.dart';

/// Last step: the OTP sent to the signed-in number confirms the request.
Future<void> showDeleteAccountOtpSheet(
  BuildContext context,
  DeleteAccountProvider provider,
) => showMovezoModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) =>
      ChangeNotifierProvider.value(value: provider, child: const _OtpSheet()),
);

class _OtpSheet extends StatefulWidget {
  const _OtpSheet();

  @override
  State<_OtpSheet> createState() => _OtpSheetState();
}

class _OtpSheetState extends State<_OtpSheet> {
  static const _resendWait = 30;

  final _otp = TextEditingController();
  Timer? _timer;
  int _seconds = _resendWait;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otp.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    _seconds = _resendWait;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _seconds--);
      if (_seconds <= 0) timer.cancel();
    });
  }

  Future<void> _resend() async {
    final sent = await context.read<DeleteAccountProvider>().resendOtp(
      language: context.locale.languageCode,
    );
    if (!mounted || !sent) return;
    _otp.clear();
    setState(_startCountdown);
  }

  Future<void> _confirm() async {
    final provider = context.read<DeleteAccountProvider>();
    final done = await provider.confirm(_otp.text);
    // The sheet may already be closing; never pop the screen behind it.
    if (done && mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      AppNavigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DeleteAccountProvider>();
    final error = Theme.of(context).colorScheme.error;
    final complete = _otp.text.length == OtpProvider.otpLength;
    return PopScope(
      canPop: !provider.isBusy,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            20,
            MovezoLayout.pageHorizontalPadding,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'delete_account_otp_title'.tr(),
                style: DeleteAccountCard.titleStyle,
              ),
              const SizedBox(height: 8),
              Text(
                (provider.isOtpVerified
                        ? 'delete_account_otp_verified'.tr()
                        : 'delete_account_otp_body'.tr(
                            args: [maskPhone(provider.phone)],
                          ))
                    .localizeDigits(context),
                style: DeleteAccountCard.bodyStyle,
              ),
              const SizedBox(height: 16),
              if (!provider.isOtpVerified)
                OtpBoxesInput(
                  key: const ValueKey('delete-account-otp'),
                  controller: _otp,
                  length: OtpProvider.otpLength,
                  enabled: !provider.isBusy,
                  onChanged: (_) => setState(() {}),
                ),
              if (provider.hasFailed) ...[
                const SizedBox(height: 8),
                Text(
                  provider.errorMessage ?? 'delete_account_failed'.tr(),
                  key: const ValueKey('delete-account-otp-error'),
                  style: TextStyle(color: error),
                ),
              ],
              const SizedBox(height: 16),
              MovezoSheetPrimaryButton(
                key: const ValueKey('delete-account-submit'),
                label: 'delete_account_submit'.tr(),
                busy: provider.isBusy,
                onPressed: !(complete || provider.isOtpVerified)
                    ? null
                    : _confirm,
              ),
              if (!provider.isOtpVerified)
                TextButton(
                  onPressed: provider.isBusy || _seconds > 0 ? null : _resend,
                  child: Text(
                    _seconds > 0
                        ? '${'resend_in'.tr()} $_seconds'.localizeDigits(
                            context,
                          )
                        : 'send_again'.tr(),
                  ),
                ),
              TextButton(
                onPressed: provider.isBusy
                    ? null
                    : () => AppNavigator.pop(context),
                child: Text('cancel'.tr()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
