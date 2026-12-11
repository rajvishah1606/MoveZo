import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../provider/referral_provider.dart';

/// Refer & Earn (Help & Support → Refer & Earn): hero, totals, the
/// customer's own code with copy / share, and the four reward steps.
class ReferEarnScreen extends StatelessWidget {
  const ReferEarnScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => ReferralProvider()..load(),
    child: const _ReferEarnView(),
  );
}

const _ink = Color(0xFF1E293B);
const _muted = Color(0xFF64748B);

class _ReferEarnView extends StatelessWidget {
  const _ReferEarnView();

  Future<void> _share(BuildContext context, String code) async {
    if (code.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(
        subject: 'refer_share_subject'.tr(),
        text: 'refer_share_text'.tr(namedArgs: {'code': code}),
      ),
    );
  }

  Future<void> _copy(BuildContext context, String code) async {
    if (code.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('refer_code_copied'.tr())));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReferralProvider>();
    final summary = provider.summary;
    final code = summary?.code ?? '';
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: 'refer_earn_title'.tr(),
        subtitle: 'refer_earn_subtitle'.tr(),
      ),
      body: RefreshIndicator(
        onRefresh: provider.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            8,
            MovezoLayout.pageHorizontalPadding,
            28,
          ),
          children: [
            _Hero(onReferNow: () => _share(context, code)),
            const SizedBox(height: 12),
            Row(
              children: [
                _StatCard(
                  key: const ValueKey('refer-total-earnings'),
                  icon: Icons.paid_outlined,
                  value: 'refer_pts'.tr(
                    namedArgs: {'points': '${summary?.totalEarnings ?? 0}'},
                  ),
                  label: 'refer_total_earnings'.tr(),
                ),
                const SizedBox(width: 8),
                _StatCard(
                  key: const ValueKey('refer-successful'),
                  icon: Icons.how_to_reg_outlined,
                  value: '${summary?.successfulReferrals ?? 0}',
                  label: 'refer_successful'.tr(),
                ),
                const SizedBox(width: 8),
                _StatCard(
                  key: const ValueKey('refer-pending'),
                  icon: Icons.hourglass_bottom_rounded,
                  value: '${summary?.pendingReferrals ?? 0}',
                  label: 'refer_pending'.tr(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _CodeCard(
              code: code,
              isLoading: provider.isLoading && summary == null,
              error: summary == null ? provider.error : null,
              onRetry: provider.load,
              onCopy: () => _copy(context, code),
              onShare: () => _share(context, code),
            ),
            const SizedBox(height: 22),
            for (var i = 1; i <= 4; i++)
              _Step(
                number: i,
                title: 'refer_step_${i}_title'.tr(),
                body: 'refer_step_${i}_body'.tr(),
                isLast: i == 4,
              ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onReferNow});

  final VoidCallback onReferNow;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('refer-hero'),
    decoration: BoxDecoration(
      color: const Color(0xFFEFF4FF),
      borderRadius: BorderRadius.circular(22),
    ),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        Positioned(
          right: 0,
          bottom: 0,
          child: Image.asset(CommonImages.referEarn, height: 150),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 22),
          child: Row(
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'refer_hero_title_1'.tr(),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                        height: 1.15,
                      ),
                    ),
                    Text(
                      'refer_hero_title_2'.tr(),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: colorsecondary,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'refer_hero_body'.tr(),
                      style: const TextStyle(
                        fontSize: Fonts.sizeRegular,
                        color: _ink,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      key: const ValueKey('refer-now'),
                      onPressed: onReferNow,
                      style: FilledButton.styleFrom(
                        backgroundColor: _ink,
                        visualDensity: VisualDensity.compact,
                        shape: const StadiumBorder(),
                      ),
                      child: Text('refer_now'.tr()),
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 4),
            ],
          ),
        ),
      ],
    ),
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    super.key,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF1FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: colorsecondary, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: _muted),
          ),
        ],
      ),
    ),
  );
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({
    required this.code,
    required this.isLoading,
    required this.error,
    required this.onRetry,
    required this.onCopy,
    required this.onShare,
  });

  final String code;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'refer_your_code'.tr(),
          style: const TextStyle(
            fontSize: Fonts.sizeBold,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          key: const ValueKey('refer-code-box'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Expanded(
                child: isLoading
                    ? const SizedBox(
                        height: 22,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      )
                    : error != null
                    ? GestureDetector(
                        onTap: onRetry,
                        child: Text(
                          '$error · ${'retry'.tr()}',
                          style: const TextStyle(color: Colors.red),
                        ),
                      )
                    : Text(
                        code.isEmpty ? '—' : code,
                        key: const ValueKey('refer-code'),
                        style: const TextStyle(
                          fontSize: 20,
                          letterSpacing: 0.5,
                          color: _ink,
                        ),
                      ),
              ),
              IconButton(
                key: const ValueKey('refer-copy'),
                onPressed: code.isEmpty ? null : onCopy,
                icon: Icon(Icons.copy_rounded, color: colorsecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: primaryGradient,
              borderRadius: BorderRadius.circular(12),
            ),
            child: ElevatedButton.icon(
              key: const ValueKey('refer-share'),
              onPressed: code.isEmpty ? null : onShare,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                disabledBackgroundColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: Icon(Icons.share_outlined, color: colorWhite, size: 20),
              label: Text(
                'refer_share_invite'.tr(),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colorWhite,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.body,
    required this.isLast,
  });

  final int number;
  final String title;
  final String body;
  final bool isLast;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 44,
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: primaryGradient,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$number',
                  style: TextStyle(
                    color: colorWhite,
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(width: 2, color: const Color(0xFFD5DAE3)),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 2, bottom: isLast ? 0 : 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: Fonts.sizeBold,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: Fonts.sizeRegular,
                    color: _muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
