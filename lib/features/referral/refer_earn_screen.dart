import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/color_constant.dart';
import '../../core/constants/common_app_bar.dart';
import '../../core/constants/common_font.dart';
import '../../core/constants/layout_constants.dart';
import '../../core/services/api_error_message.dart';
import 'referral_repository.dart';

/// Refer & Earn: the customer's code, sharing it, and progress to the
/// Flex 15 unlock (3 successful referrals, owner rule of 30 Nov 2026).
class ReferEarnScreen extends StatefulWidget {
  const ReferEarnScreen({super.key, this.repository});

  final ReferralRepository? repository;

  @override
  State<ReferEarnScreen> createState() => _ReferEarnScreenState();
}

class _ReferEarnScreenState extends State<ReferEarnScreen> {
  late final ReferralRepository _repository =
      widget.repository ?? ReferralRepository();
  ReferralSummary? _summary;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await _repository.summary();
      if (!mounted) return;
      setState(() => _summary = summary);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = userFacingError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('refer_code_copied'.tr()),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _share(ReferralSummary summary) => SharePlus.instance.share(
    ShareParams(
      subject: 'refer_share_subject'.tr(),
      text: summary.inviteLink.isEmpty
          ? 'refer_share_text'.tr(args: [summary.code])
          : 'refer_share_text_link'.tr(
              args: [summary.code, summary.inviteLink],
            ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: 'refer_title'.tr(),
        subtitle: 'refer_screen_subtitle'.tr(),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: MovezoLayout.pageHorizontalPadding,
            vertical: 16,
          ),
          children: [
            if (_loading && summary == null)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null && summary == null)
              _ErrorState(message: _error!, onRetry: _load)
            else if (summary != null) ...[
              _CodeCard(
                code: summary.code,
                onCopy: summary.code.isEmpty ? null : () => _copy(summary.code),
                onShare: summary.code.isEmpty ? null : () => _share(summary),
              ),
              const SizedBox(height: 16),
              _FlexProgress(summary: summary),
              const SizedBox(height: 16),
              _HowItWorks(),
            ],
          ],
        ),
      ),
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.code, this.onCopy, this.onShare});

  final String code;
  final VoidCallback? onCopy;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: primaryGradient,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'refer_your_code'.tr(),
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: SelectableText(
                code.isEmpty ? '—' : code,
                key: const ValueKey('refer-code'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('refer-copy'),
              tooltip: 'refer_copy'.tr(),
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const ValueKey('refer-share'),
            onPressed: onShare,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: colorsecondary,
            ),
            icon: const Icon(Icons.share_rounded),
            label: Text('refer_share'.tr()),
          ),
        ),
      ],
    ),
  );
}

class _FlexProgress extends StatelessWidget {
  const _FlexProgress({required this.summary});

  final ReferralSummary summary;

  @override
  Widget build(BuildContext context) {
    const target = ReferralSummary.flexUnlockReferrals;
    final done = summary.successfulReferrals.clamp(0, target);
    return Container(
      key: const ValueKey('refer-flex-progress'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE3E8FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            summary.flexUnlocked
                ? 'refer_flex_unlocked'.tr()
                : 'refer_flex_progress'.tr(args: ['$done', '$target']),
            style: const TextStyle(
              fontSize: Fonts.sizeBold + 1,
              fontWeight: FontWeight.w700,
              fontFamily: Fonts.helveticaBold,
              color: Color(0xFF1F1F1F),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < target; i++) ...[
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < done
                          ? colorsecondary
                          : const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                if (i < target - 1) const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'refer_flex_hint'.tr(),
            style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
          ),
          if (summary.pendingReferrals > 0) ...[
            const SizedBox(height: 6),
            Text(
              'refer_pending'.tr(args: ['${summary.pendingReferrals}']),
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
            ),
          ],
        ],
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'refer_how_title'.tr(),
        style: const TextStyle(
          fontSize: Fonts.sizeBold,
          fontWeight: FontWeight.w700,
          fontFamily: Fonts.helveticaBold,
        ),
      ),
      const SizedBox(height: 8),
      for (final key in const ['refer_how_1', 'refer_how_2', 'refer_how_3'])
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  '),
              Expanded(
                child: Text(
                  key.tr(),
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF4B5563),
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 60),
    child: Column(
      children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: Text('retry'.tr())),
      ],
    ),
  );
}
