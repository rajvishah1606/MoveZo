import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/api_error_message.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../routes/app_navigator.dart';
import '../model/support_ticket.dart';
import '../provider/support_ticket_provider.dart';
import '../widgets/support_ticket_widgets.dart';
import 'support_chat_screen.dart';
import '../widgets/support_widgets.dart';

/// One support ticket: status, support's latest reply, details, photos and
/// the customer-visible history (`GET /support/tickets/{ticketId}`). Pull to
/// refresh; a missing / not-owned ticket (404) shows an unavailable state.
class SupportTicketDetailScreen extends StatefulWidget {
  const SupportTicketDetailScreen({
    required this.ticketId,
    this.initial,
    this.provider,
    super.key,
  });

  final String ticketId;

  /// Shown while the detail loads (list row or create response).
  final SupportTicket? initial;

  /// Injectable for tests; otherwise the app-wide provider (or a local one).
  final SupportTicketProvider? provider;

  @override
  State<SupportTicketDetailScreen> createState() =>
      _SupportTicketDetailScreenState();
}

class _SupportTicketDetailScreenState extends State<SupportTicketDetailScreen> {
  late final SupportTicketProvider? _shared = _maybeShared();
  late final SupportTicketProvider _provider =
      widget.provider ?? _shared ?? SupportTicketProvider();

  late SupportTicket? _ticket = widget.initial;
  bool _loading = true;
  bool _unavailable = false;
  String? _error;

  SupportTicketProvider? _maybeShared() {
    try {
      return context.read<SupportTicketProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    if (widget.provider == null && _shared == null) _provider.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ticket = await _provider.fetchTicket(widget.ticketId);
      if (!mounted) return;
      setState(() {
        _ticket = ticket.mergedOver(_ticket);
        _unavailable = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _unavailable = error.statusCode == 404;
        _error = error.message;
      });
    } catch (error) {
      if (mounted) setState(() => _error = userFacingError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.ticketId));
    if (!mounted) return;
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
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: colorbackground,
    appBar: CommonAppBar(
      title: 'support_request_details'.tr(),
      subtitle: 'support_request_details_sub'.tr(),
      subtitleMaxLines: 2,
    ),
    body: RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          8,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        children: _content(),
      ),
    ),
  );

  List<Widget> _content() {
    final ticket = _ticket;
    if (_unavailable) {
      return [_notice('support_ticket_unavailable'.tr())];
    }
    if (ticket == null) {
      if (_loading) {
        return const [
          SizedBox(height: 120),
          Center(child: CircularProgressIndicator()),
        ];
      }
      return [_notice(_error ?? 'support_ticket_unavailable'.tr())];
    }
    final reply = ticket.response;
    return [
      if (_loading) const LinearProgressIndicator(minHeight: 2),
      // "We're working on your request" only while the ticket is still open.
      if (const {
        SupportTicketStatus.open,
        SupportTicketStatus.underReview,
        SupportTicketStatus.inProgress,
      }.contains(ticket.status)) ...[
        SupportBanner(
          title: 'support_working_title'.tr(),
          subtitle: 'support_working_sub'.tr(),
          image: CommonImages.support_services,
          backgroundImage: CommonImages.supportRequestBanner,
          showChatButton: false,
          light: true,
        ),
        const SizedBox(height: 10),
      ],
      if (_error != null) ...[
        Text(_error!, style: supportText(10, FontWeight.w400, Colors.red)),
        const SizedBox(height: 8),
      ],
      // Ticket ID + status.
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
                    style: supportText(9, FontWeight.w400, supportMuted),
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            widget.ticketId,
                            key: const ValueKey('support-detail-ticket-id'),
                            style: supportText(12, FontWeight.w700),
                          ),
                        ),
                      ),
                      InkWell(
                        key: const ValueKey('support-detail-copy'),
                        onTap: _copy,
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.copy_rounded,
                            size: 16,
                            color: supportIconTint,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SupportTicketStatusPill(
              ticket.status,
              key: const ValueKey('support-detail-status'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      // Support's latest customer-visible reply.
      SupportCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'support_ticket_response'.tr(),
              style: supportText(11, FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              reply ?? 'support_ticket_no_response'.tr(),
              key: const ValueKey('support-detail-response'),
              style: supportText(
                11,
                FontWeight.w400,
                reply == null ? supportMuted : supportTitle,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      SupportCard(
        child: Column(
          children: [
            _row(
              'support_issue'.tr(),
              supportTicketTitle(ticket),
              icon: Icons.description_outlined,
            ),
            _row('support_ticket_category'.tr(), supportTicketCategory(ticket)),
            if (ticket.orderReference != null)
              _row('support_order_id'.tr(), ticket.orderReference!),
            _row(
              'support_submitted_on'.tr(),
              supportTicketDate(ticket.createdAt),
              icon: Icons.calendar_today_outlined,
            ),
            if (ticket.firstResponseDueAt != null &&
                ticket.status == SupportTicketStatus.open)
              _row(
                'support_expected_response'.tr(),
                supportTicketDate(ticket.firstResponseDueAt),
                icon: Icons.schedule,
              ),
            if (ticket.resolvedAt != null)
              _row(
                'support_ticket_resolved_on'.tr(),
                supportTicketDate(ticket.resolvedAt),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      SupportCard(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 14),
        child: SupportTicketProgress(ticket: ticket),
      ),
      if (ticket.description != null) ...[
        const SizedBox(height: 10),
        SupportCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'support_describe'.tr(),
                style: supportText(11, FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                ticket.description!,
                style: supportText(11, FontWeight.w400),
              ),
            ],
          ),
        ),
      ],
      if (ticket.attachmentUrls.isNotEmpty) ...[
        const SizedBox(height: 10),
        SupportCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'support_ticket_photos'.tr(),
                style: supportText(11, FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final path in ticket.attachmentUrls)
                    SupportAttachmentThumb(path: path, provider: _provider),
                ],
              ),
            ],
          ),
        ),
      ],
      if (ticket.history.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text(
          'support_ticket_history'.tr(),
          style: supportText(12, FontWeight.w700),
        ),
        const SizedBox(height: 8),
        SupportCard(
          child: Column(
            children: [
              for (final (index, event) in ticket.history.reversed.indexed)
                _HistoryEntry(
                  event: event,
                  isLast: index == ticket.history.length - 1,
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),
      SupportPrimaryButton(
        key: const ValueKey('support-want-chat'),
        label: 'support_want_chat'.tr(),
        onPressed: () => AppNavigator.pushRoute(
          context,
          MaterialPageRoute(builder: (_) => SupportChatScreen(ticket: ticket)),
        ),
      ),
    ];
  }

  Widget _row(String label, String value, {IconData? icon}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: supportIconTint),
          const SizedBox(width: 8),
        ],
        Text(label, style: supportText(10, FontWeight.w400, supportMuted)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value.localizeDigits(context),
            textAlign: TextAlign.right,
            style: supportText(10, FontWeight.w500),
          ),
        ),
      ],
    ),
  );

  Widget _notice(String text) => Padding(
    padding: const EdgeInsets.only(top: 96),
    child: Column(
      key: const ValueKey('support-detail-unavailable'),
      children: [
        const Icon(
          Icons.confirmation_number_outlined,
          size: 40,
          color: supportMuted,
        ),
        const SizedBox(height: 10),
        Text(
          text,
          textAlign: TextAlign.center,
          style: supportText(11, FontWeight.w400, supportMuted),
        ),
      ],
    ),
  );
}

/// Newest-first timeline entry: status, support's remark and time.
class _HistoryEntry extends StatelessWidget {
  const _HistoryEntry({required this.event, required this.isLast});

  final SupportTicketEvent event;
  final bool isLast;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 14,
          child: Column(
            children: [
              const SizedBox(height: 3),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: event.status.colors.$2,
                  shape: BoxShape.circle,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 1.2,
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    color: const Color(0xFFD9D9D9),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        event.status.labelKey.tr(),
                        style: supportText(11, FontWeight.w600),
                      ),
                    ),
                    Text(
                      supportTicketDate(
                        event.createdAt,
                      ).localizeDigits(context),
                      style: supportText(9, FontWeight.w400, supportMuted),
                    ),
                  ],
                ),
                if (event.response != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    event.response!,
                    style: supportText(10, FontWeight.w400, supportMuted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
