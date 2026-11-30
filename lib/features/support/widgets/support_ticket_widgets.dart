import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/common_images.dart';
import '../../../core/utlis/localization_extension.dart';
import '../model/support_catalog.dart';
import '../model/support_ticket.dart';
import '../provider/support_ticket_provider.dart';
import 'support_widgets.dart';

/// Icon drawn in a status pill (design: clock for Open, sync for In
/// Progress / Under Review).
IconData supportStatusIcon(SupportTicketStatus status) => switch (status) {
  SupportTicketStatus.open => Icons.schedule,
  SupportTicketStatus.underReview ||
  SupportTicketStatus.inProgress => Icons.sync,
  SupportTicketStatus.resolved => Icons.check_circle_outline,
  SupportTicketStatus.rejected => Icons.cancel_outlined,
  SupportTicketStatus.closed => Icons.lock_outline,
};

/// Coloured status pill with its icon (Open, Under Review, In Progress,
/// Resolved, Rejected, Closed).
class SupportTicketStatusPill extends StatelessWidget {
  const SupportTicketStatusPill(this.status, {super.key});

  final SupportTicketStatus status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = status.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(supportStatusIcon(status), size: 12, color: foreground),
          const SizedBox(width: 4),
          Text(
            status.labelKey.tr(),
            style: supportText(9, FontWeight.w500, foreground),
          ),
        ],
      ),
    );
  }
}

/// Issue title for a ticket: the app's own label for a known `issueType`,
/// else the humanised slug.
String supportTicketTitle(SupportTicket ticket) {
  final key = supportIssueTitleKey(ticket.issueType);
  if (key != null) return key.tr();
  final slug = ticket.issueType;
  return slug == null ? 'support_ticket'.tr() : humanizeSupportSlug(slug);
}

/// Category label for a ticket's API category.
String supportTicketCategory(SupportTicket ticket) {
  final key = supportCategoryTitleKey(ticket.category);
  if (key != null) return key.tr();
  final slug = ticket.category;
  return slug == null ? '' : humanizeSupportSlug(slug);
}

/// "21 Nov 2026, 08:00 AM".
String supportTicketDate(DateTime? value) =>
    value == null ? '--' : DateFormat('d MMM yyyy, hh:mm a').format(value);

/// One row of My Support Request: ticket ID, issue, date and status pill.
/// Rows sit inside one white card and are separated by dividers.
class SupportTicketCard extends StatelessWidget {
  const SupportTicketCard({required this.ticket, this.onTap, super.key});

  final SupportTicket ticket;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SupportIconBadge(CommonImages.ticket, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ticket.id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: supportText(13, FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  supportTicketTitle(ticket),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: supportText(11, FontWeight.w400, supportMuted),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 11,
                      color: supportMuted,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        supportTicketDate(
                          ticket.createdAt,
                        ).localizeDigits(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: supportText(10, FontWeight.w400, supportMuted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SupportTicketStatusPill(ticket.status),
        ],
      ),
    ),
  );
}

/// Submitted → In Review → Resolution → Cancel tracker (Figma "Request
/// Details"). A step is done once the ticket reached it; the blue line runs
/// to the last done step. Dates come from the ticket history.
class SupportTicketProgress extends StatelessWidget {
  const SupportTicketProgress({required this.ticket, super.key});

  final SupportTicket ticket;

  static const _reviewStates = {
    SupportTicketStatus.underReview,
    SupportTicketStatus.inProgress,
    SupportTicketStatus.resolved,
    SupportTicketStatus.closed,
  };

  DateTime? _firstAt(bool Function(SupportTicketStatus) match) {
    for (final event in ticket.history) {
      if (match(event.status)) return event.createdAt;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final status = ticket.status;
    final inReview = _reviewStates.contains(status);
    final resolved =
        status == SupportTicketStatus.resolved ||
        status == SupportTicketStatus.closed;
    final cancelled = status == SupportTicketStatus.rejected;
    final steps = [
      ('support_step_submitted', true, ticket.createdAt),
      (
        'support_step_in_review',
        inReview || resolved || cancelled,
        _firstAt(_reviewStates.contains),
      ),
      (
        'support_step_resolution',
        resolved,
        ticket.resolvedAt ??
            _firstAt(
              (s) =>
                  s == SupportTicketStatus.resolved ||
                  s == SupportTicketStatus.closed,
            ),
      ),
      (
        'support_step_cancel',
        cancelled,
        _firstAt((s) => s == SupportTicketStatus.rejected),
      ),
    ];
    final lastDone = steps.lastIndexWhere((step) => step.$2);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final column = width / steps.length;
        final lineStart = column / 2;
        final lineEnd = width - column / 2;
        final doneEnd = lineStart + lastDone * column;
        return Stack(
          children: [
            Positioned(
              left: lineStart,
              width: lineEnd - lineStart,
              top: 11,
              child: Container(height: 3, color: const Color(0xFFE3E3E8)),
            ),
            Positioned(
              left: lineStart,
              width: doneEnd - lineStart,
              top: 11,
              child: Container(height: 3, color: supportBlue),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final step in steps)
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: step.$2 ? supportBlue : Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: step.$2
                                  ? supportBlue
                                  : const Color(0xFFBDBDC6),
                              width: 1.5,
                            ),
                          ),
                          child: step.$2
                              ? const Icon(
                                  Icons.check,
                                  size: 15,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          step.$1.tr(),
                          textAlign: TextAlign.center,
                          style: supportText(10, FontWeight.w500),
                        ),
                        if (step.$2 && step.$3 != null)
                          Text(
                            DateFormat(
                              'd MMM yyyy,\nhh:mm a',
                            ).format(step.$3!).localizeDigits(context),
                            textAlign: TextAlign.center,
                            style: supportText(
                              8,
                              FontWeight.w400,
                              supportMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Protected ticket photo, loaded with the customer's bearer token.
class SupportAttachmentThumb extends StatefulWidget {
  const SupportAttachmentThumb({
    required this.path,
    required this.provider,
    this.size = 64,
    super.key,
  });

  final String path;
  final SupportTicketProvider provider;
  final double size;

  @override
  State<SupportAttachmentThumb> createState() => _SupportAttachmentThumbState();
}

class _SupportAttachmentThumbState extends State<SupportAttachmentThumb> {
  late Future<Uint8List> _bytes = widget.provider.attachmentBytes(widget.path);

  @override
  void didUpdateWidget(SupportAttachmentThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _bytes = widget.provider.attachmentBytes(widget.path);
    }
  }

  void _open(Uint8List bytes) => showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      child: InteractiveViewer(child: Image.memory(bytes)),
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _bytes,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      final Widget child;
      if (bytes != null) {
        child = Image.memory(bytes, fit: BoxFit.cover);
      } else if (snapshot.hasError) {
        child = const Icon(Icons.broken_image_outlined, color: supportMuted);
      } else {
        child = const Center(
          child: SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      }
      return GestureDetector(
        onTap: bytes == null ? null : () => _open(bytes),
        child: Container(
          width: widget.size,
          height: widget.size,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFFF5F5F5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: child,
        ),
      );
    },
  );
}
