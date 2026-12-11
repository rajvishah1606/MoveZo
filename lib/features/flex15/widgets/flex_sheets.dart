import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/widgets/legal_consent.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../core/widgets/movezo_info_button.dart';
import '../model/flex_models.dart';
import '../service/flex_api.dart';

/// Flex 15 accent (Figma Flex frames).
const flexPurple = Color(0xFF6D35D9);
const flexPurpleSoft = Color(0xFFF4F0FF);

/// A confirmed match.
const flexGreen = Color(0xFF1F8A4C);

const _titleColor = Color(0xFF1F1F1F);
const _mutedColor = Color(0xFF4F4F53);

TextStyle _style(double size, FontWeight weight, [Color color = _titleColor]) =>
    TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: Fonts.sizeFor(size, weight),
      fontWeight: weight,
      color: color,
      height: 1.35,
    );

/// Whole rupees when exact, otherwise two decimals.
String flexRupees(int paise) {
  final rupees = paiseToRupees(paise);
  return '₹${paise % 100 == 0 ? rupees.toStringAsFixed(0) : rupees.toStringAsFixed(2)}';
}

/// Localized text for a Flex eligibility reason key.
String flexReasonText(String reason) {
  final key = 'flex_reason_$reason';
  final text = key.tr();
  return text == key ? 'flex_reason_unknown'.tr() : text;
}

/// Why Flex is locked, one line per distinct reason.
String flexLockedMessage(FlexEligibility eligibility) {
  final lines = {
    for (final reason in eligibility.lockReasons) flexReasonText(reason),
  };
  if (lines.isEmpty) return 'flex_unavailable'.tr();
  final done = eligibility.successfulReferrals;
  final progress = eligibility.needsReferrals && done != null
      ? [
          'flex_referral_progress'.tr(
            namedArgs: {
              'done':
                  '${done.clamp(0, eligibility.minimumSuccessfulReferrals)}',
              'needed': '${eligibility.minimumSuccessfulReferrals}',
            },
          ),
        ]
      : const <String>[];
  return '${'flex_locked'.tr()}\n${[...lines, ...progress].join('\n')}';
}

/// The matching window when the server has not said (spec: Flex 15, 28 Nov
/// 2026). Flex 15 is the normal fare: no saving, no limit, no unlock.
const _defaultWindowMinutes = 15;

/// Renders `**bold**` markers in a localized string.
Widget flexRichText(String text, TextStyle style) {
  final bold = style.copyWith(fontWeight: FontWeight.w700, color: _titleColor);
  final parts = text.split('**');
  return Text.rich(
    TextSpan(
      style: style,
      children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(text: parts[i], style: i.isOdd ? bold : null),
      ],
    ),
  );
}

/// The six checked points shared by both Flex sheets.
class _FlexPoints extends StatelessWidget {
  const _FlexPoints({required this.windowMinutes});

  final int windowMinutes;

  @override
  Widget build(BuildContext context) {
    final lines = [
      'flex_pt_later'.tr(args: ['$windowMinutes']),
      'flex_pt_parcel'.tr(),
      'flex_pt_pay'.tr(),
      'flex_pt_direct'.tr(),
      'flex_pt_cancel'.tr(),
      'flex_pt_switch'.tr(),
    ];
    return Column(
      children: [
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Plain check mark: no circle behind it.
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Icon(Icons.check, size: 20, color: flexPurple),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: flexRichText(
                    line,
                    _style(14, FontWeight.w400, _titleColor),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "How Flex 15 works": the read-only explainer, opened from the Wait & Save
/// card and the offer sheet.
Future<void> showFlexHowItWorksSheet(
  BuildContext context, {
  int windowMinutes = _defaultWindowMinutes,
}) => showMovezoModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (sheetContext) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Grabber(),
          const SizedBox(height: 16),
          const _FlexBadge(),
          const SizedBox(height: 8),
          Text('flex_how_title'.tr(), style: _style(22, FontWeight.w700)),
          const SizedBox(height: 16),
          _FlexPoints(windowMinutes: windowMinutes),
          _TermsLink(
            label: 'flex_read_full'.tr(),
            arrow: true,
            onTap: () => _openFullTerms(sheetContext),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            key: const ValueKey('flex-got-it'),
            onPressed: () => Navigator.pop(sheetContext),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              side: BorderSide(color: colorsecondary, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text('flex_got_it'.tr(), style: _style(17, FontWeight.w500)),
          ),
        ],
      ),
    ),
  ),
);

void _openFullTerms(BuildContext context) =>
    openLegalDocument(context, LegalDocument.flexTerms);

class _Grabber extends StatelessWidget {
  const _Grabber();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 60,
      height: 5,
      decoration: BoxDecoration(
        color: const Color(0xFFE3E3E8),
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}

class _FlexBadge extends StatelessWidget {
  const _FlexBadge();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: flexPurpleSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'flex_badge'.tr(),
        style: _style(11, FontWeight.w700, flexPurple),
      ),
    ),
  );
}

class _TermsLink extends StatelessWidget {
  const _TermsLink({
    required this.label,
    required this.onTap,
    this.arrow = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool arrow;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: _style(14, FontWeight.w600, flexPurple).copyWith(
              decoration: TextDecoration.underline,
              decorationColor: flexPurple,
            ),
          ),
          if (arrow) ...[
            const SizedBox(width: 6),
            Icon(Icons.arrow_forward, size: 16, color: flexPurple),
          ],
        ],
      ),
    ),
  );
}

/// "Before your first Flex booking": rules, consent checkbox and the
/// "Agree & book" button, disabled until the box is ticked. [payNowPaise] is
/// the fare shown on the button (omitted without a quote).
/// Returns true when the customer agrees.
Future<bool> showFlexRulesSheet(
  BuildContext context, {
  int? payNowPaise,
  int windowMinutes = _defaultWindowMinutes,
}) async =>
    await showMovezoModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FlexRulesSheet(
        payNowPaise: payNowPaise,
        windowMinutes: windowMinutes,
      ),
    ) ??
    false;

class _FlexRulesSheet extends StatefulWidget {
  const _FlexRulesSheet({
    required this.payNowPaise,
    required this.windowMinutes,
  });

  final int? payNowPaise;
  final int windowMinutes;

  @override
  State<_FlexRulesSheet> createState() => _FlexRulesSheetState();
}

class _FlexRulesSheetState extends State<_FlexRulesSheet> {
  bool _agreed = false;

  /// Agreeing is possible only once the terms text has loaded.
  bool _termsLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadTerms();
  }

  Future<void> _loadTerms() async {
    final terms = await FlexApi().publishedTerms();
    if (!mounted) return;
    setState(() => _termsLoaded = terms != null);
  }

  @override
  Widget build(BuildContext context) {
    final amount = widget.payNowPaise;
    final label = amount == null
        ? 'flex_agree_book_plain'.tr()
        : 'flex_agree_book'.tr(args: [flexRupees(amount)]);
    final link = _style(14, FontWeight.w500, colorsecondary).copyWith(
      decoration: TextDecoration.underline,
      decorationColor: colorsecondary,
    );
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Grabber(),
            const SizedBox(height: 20),
            Text('flex_first_title'.tr(), style: _style(22, FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'flex_first_subtitle'.tr(),
              style: _style(13, FontWeight.w400, colorDarkGrey),
            ),
            const SizedBox(height: 16),
            _FlexPoints(windowMinutes: widget.windowMinutes),
            InkWell(
              key: const ValueKey('flex-agree-row'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _agreed = !_agreed),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAFA),
                  border: Border.all(color: const Color(0xFFE6E6EA)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: Checkbox(
                        key: const ValueKey('flex-agree-checkbox'),
                        value: _agreed,
                        activeColor: colorsecondary,
                        onChanged: (value) =>
                            setState(() => _agreed = value ?? false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: _style(14, FontWeight.w400, _mutedColor),
                          children: [
                            TextSpan(text: 'flex_agree_a'.tr()),
                            TextSpan(
                              text: 'flex_agree_terms'.tr(),
                              style: link,
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => _openFullTerms(context),
                            ),
                            TextSpan(text: 'flex_agree_and'.tr()),
                            TextSpan(
                              text: 'flex_agree_policy'.tr(),
                              style: link,
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => launchUrl(
                                  Uri.parse(
                                    ApiEndpoints.cancellationPolicyPage,
                                  ),
                                  mode: LaunchMode.externalApplication,
                                ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            IgnorePointer(
              ignoring: !_agreed || !_termsLoaded,
              child: AnimatedOpacity(
                opacity: _agreed && _termsLoaded ? 1 : 0.45,
                duration: const Duration(milliseconds: 150),
                child: MovezoSheetPrimaryButton(
                  key: const ValueKey('flex-rules-accept'),
                  label: label,
                  onPressed: () => Navigator.pop(context, true),
                ),
              ),
            ),
            if (!_agreed || !_termsLoaded) ...[
              const SizedBox(height: 10),
              Center(
                child: Text(
                  (_agreed ? 'flex_terms_pending' : 'flex_tick_to_continue')
                      .tr(),
                  style: _style(13, FontWeight.w400, colorDarkGrey),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The bill before booking: the normal fare the partner is paid; true =
/// book.
Future<bool> showFlexConfirmSheet(
  BuildContext context, {
  required FlexEligibility eligibility,
  required double fareRupees,
  String? paymentMethod,
}) async =>
    await showMovezoModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FlexConfirmSheet(
        eligibility: eligibility,
        fareRupees: fareRupees,
        paymentMethod: paymentMethod,
      ),
    ) ??
    false;

/// Wallet or Razorpay for a Flex booking (`WALLET` / `RAZORPAY`); null when
/// the sheet is dismissed. Flex is paid online, so there is no cash choice.
Future<String?> showFlexPaymentSheet(BuildContext context) =>
    showMovezoModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _FlexPaymentSheet(),
    );

class _FlexPaymentSheet extends StatelessWidget {
  const _FlexPaymentSheet();

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Grabber(),
          const SizedBox(height: 16),
          Text('flex_pay_title'.tr(), style: _style(20, FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'flex_pay_subtitle'.tr(),
            style: _style(13, FontWeight.w400, _mutedColor),
          ),
          const SizedBox(height: 16),
          _PayOption(
            key: const ValueKey('flex-pay-wallet'),
            label: 'flex_pay_wallet'.tr(),
            method: 'WALLET',
          ),
          const SizedBox(height: 10),
          _PayOption(
            key: const ValueKey('flex-pay-razorpay'),
            label: 'flex_pay_razorpay'.tr(),
            method: 'RAZORPAY',
          ),
        ],
      ),
    ),
  );
}

class _PayOption extends StatelessWidget {
  const _PayOption({required this.label, required this.method, super.key});

  final String label;
  final String method;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => Navigator.pop(context, method),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE6E6EA)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: _style(15, FontWeight.w600))),
          Icon(Icons.chevron_right_rounded, color: _mutedColor),
        ],
      ),
    ),
  );
}

class _FlexConfirmSheet extends StatelessWidget {
  const _FlexConfirmSheet({
    required this.eligibility,
    required this.fareRupees,
    this.paymentMethod,
  });

  final FlexEligibility eligibility;
  final double fareRupees;
  final String? paymentMethod;

  @override
  Widget build(BuildContext context) {
    final farePaise = (fareRupees * 100).round();
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Grabber(),
            const SizedBox(height: 16),
            const _FlexBadge(),
            const SizedBox(height: 8),
            Text('flex_confirm_title'.tr(), style: _style(20, FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'flex_confirm_body'.tr(args: ['${eligibility.windowMinutes}']),
              style: _style(13, FontWeight.w400, _mutedColor),
            ),
            const SizedBox(height: 16),
            _Row(label: 'flex_confirm_fare'.tr(), value: flexRupees(farePaise)),
            const Divider(height: 24),
            _Row(
              label: 'flex_you_pay_partner'.tr(),
              value: flexRupees(farePaise),
              bold: true,
            ),
            const SizedBox(height: 12),
            Text(
              'flex_pay_direct'.tr(
                args: [
                  paymentMethod == 'WALLET'
                      ? 'flex_pay_method_wallet'.tr()
                      : 'flex_pay_method_razorpay'.tr(),
                ],
              ),
              style: _style(12, FontWeight.w500, _titleColor),
            ),
            const SizedBox(height: 6),
            _TermsLink(
              label: 'flex_how_link'.tr(),
              onTap: () => showFlexHowItWorksSheet(
                context,
                windowMinutes: eligibility.windowMinutes,
              ),
            ),
            const SizedBox(height: 8),
            LegalNotice(
              lead: 'legal_cancel_notice'.tr(),
              documents: const [LegalDocument.cancellation],
              tail: '.',
            ),
            const SizedBox(height: 12),
            MovezoSheetPrimaryButton(
              key: const ValueKey('flex-confirm-book'),
              label: 'flex_book_pay_partner'.tr(args: [flexRupees(farePaise)]),
              onPressed: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('flex_confirm_back'.tr()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Confirms switching a matching booking to Instant at the normal fare;
/// true = send now.
Future<bool> showFlexSendNowSheet(
  BuildContext context, {
  int? farePaise,
}) async =>
    await showMovezoModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Grabber(),
              const SizedBox(height: 20),
              Text(
                farePaise == null
                    ? 'flex_send_now_title_plain'.tr()
                    : 'flex_send_now_title'.tr(args: [flexRupees(farePaise)]),
                style: _style(18, FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'flex_send_now_body'.tr(),
                style: _style(13, FontWeight.w400, _mutedColor),
              ),
              const SizedBox(height: 20),
              MovezoSheetPrimaryButton(
                key: const ValueKey('flex-send-now-confirm'),
                label: 'flex_send_now_confirm'.tr(),
                onPressed: () => Navigator.pop(sheetContext, true),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const ValueKey('flex-keep-waiting'),
                onPressed: () => Navigator.pop(sheetContext, false),
                child: Text('flex_keep_waiting'.tr()),
              ),
            ],
          ),
        ),
      ),
    ) ??
    false;

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: _style(13, bold ? FontWeight.w700 : FontWeight.w400),
          ),
        ),
        Text(
          value,
          style: _style(13, bold ? FontWeight.w700 : FontWeight.w500),
        ),
      ],
    ),
  );
}
