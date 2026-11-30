import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/common_images.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../routes/app_navigator.dart';
import '../../dashboard/provider/dashboard_provider.dart';
import '../model/support_ticket.dart';
import '../widgets/support_widgets.dart';
import 'support_ticket_detail_screen.dart';

/// Confirmation after a support query is created (Figma iPhone 17 – 137).
class RequestSubmittedScreen extends StatelessWidget {
  const RequestSubmittedScreen({
    required this.ticket,
    required this.issueTitle,
    this.orderLabel,
    this.firstResponseSlaHours,
    super.key,
  });

  /// The ticket `POST /support/tickets` created.
  final SupportTicket ticket;
  final String issueTitle;
  final String? orderLabel;

  /// `meta.firstResponseSlaHours` of the create response.
  final int? firstResponseSlaHours;

  String? get reference => ticket.id.isEmpty ? null : ticket.id;
  DateTime get submittedAt => ticket.createdAt ?? DateTime.now();

  /// "Within 4 hours" from the SLA, else "By 21 Nov, 12:00 PM" from the due
  /// time, else the generic 2–4 hours.
  String _expectedResponse() {
    final hours = firstResponseSlaHours;
    if (hours != null && hours > 0) {
      return 'support_expected_within_hours'.tr(args: ['$hours']);
    }
    final due = ticket.firstResponseDueAt;
    if (due != null) {
      return 'support_expected_by'.tr(
        args: [DateFormat('d MMM, hh:mm a').format(due)],
      );
    }
    return 'support_expected_response_value'.tr();
  }

  void _backToHome(BuildContext context) {
    try {
      context.read<DashboardProvider>().updateIndex(0);
    } catch (_) {
      // Not under the dashboard (tests); popping is enough.
    }
    AppNavigator.popToFirst(context);
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: reference!));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: supportSnackText('support_ticket_copied'.tr()),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final submitted = DateFormat(
      'd MMM yyyy, hh:mm a',
    ).format(submittedAt).localizeDigits(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _backToHome(context);
      },
      child: Scaffold(
        backgroundColor: colorbackground,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              MovezoLayout.pageHorizontalPadding,
              16,
              MovezoLayout.pageHorizontalPadding,
              24,
            ),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  CommonImages.requestSubmittedBanner,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'support_submitted_title'.tr(),
                textAlign: TextAlign.center,
                style: supportText(18, FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'support_submitted_body'.tr(),
                textAlign: TextAlign.center,
                style: supportText(10, FontWeight.w400, supportMuted),
              ),
              const SizedBox(height: 16),
              if (reference != null) ...[
                SupportCard(
                  child: Row(
                    children: [
                      const SupportIconBadge(CommonImages.ticket),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'support_ticket_id'.tr(),
                              style: supportText(
                                9,
                                FontWeight.w400,
                                supportMuted,
                              ),
                            ),
                            // Ticket IDs are UUIDs: shrink rather than cut.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                reference!,
                                key: const ValueKey('support-ticket-id'),
                                style: supportText(12, FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Keep the (possibly shrunk) ticket ID clear of the chip.
                      const SizedBox(width: 12),
                      // Compact "Copy ⧉" chip (design 137).
                      InkWell(
                        key: const ValueKey('support-copy'),
                        onTap: () => _copy(context),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: supportIconBackground,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: supportIconTint.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'support_copy'.tr(),
                                style: supportText(
                                  9,
                                  FontWeight.w500,
                                  supportIconTint,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.copy_rounded,
                                size: 12,
                                color: supportIconTint,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SupportCard(
                child: Column(
                  children: [
                    _DetailRow(
                      image: CommonImages.clock_Circle,
                      label: 'support_expected_response'.tr(),
                      value: _expectedResponse().localizeDigits(context),
                    ),
                    _DetailRow(
                      image: CommonImages.termsCondition,
                      label: 'support_issue'.tr(),
                      value: issueTitle,
                    ),
                    if (orderLabel != null)
                      _DetailRow(
                        image: CommonImages.packing_icon,
                        label: 'support_order_id'.tr(),
                        value: orderLabel!,
                      ),
                    _DetailRow(
                      image: CommonImages.calendar_icon,
                      label: 'support_submitted_on'.tr(),
                      value: submitted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              MovezoLayout.pageHorizontalPadding,
              8,
              MovezoLayout.pageHorizontalPadding,
              12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SupportPrimaryButton(
                  key: const ValueKey('support-track-request'),
                  label: 'support_track_request'.tr(),
                  onPressed: reference == null
                      ? () => showSupportComingSoon(context)
                      : () => AppNavigator.pushRoute(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SupportTicketDetailScreen(
                              ticketId: reference!,
                              initial: ticket,
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                SupportOutlinedButton(
                  key: const ValueKey('support-back-home'),
                  label: 'support_back_home'.tr(),
                  textColor: const Color(0xFF1F1F1F),
                  onPressed: () => _backToHome(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.image,
    required this.label,
    required this.value,
  });

  final String image;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        SupportImage(image, size: 16, color: supportMuted),
        const SizedBox(width: 8),
        Text(label, style: supportText(10, FontWeight.w400, supportMuted)),
        const SizedBox(width: 12),
        // Value sits at the card's right edge (design 137).
        Expanded(
          child: Text(
            value,
            key: ValueKey('support-detail-$label'),
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: supportText(10, FontWeight.w500),
          ),
        ),
      ],
    ),
  );
}
