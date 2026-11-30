import 'package:flutter/material.dart';

/// Customer support ticket statuses (`GET/POST /support/tickets`).
enum SupportTicketStatus {
  open('open'),
  underReview('under_review'),
  inProgress('in_progress'),
  resolved('resolved'),
  rejected('rejected'),
  closed('closed');

  const SupportTicketStatus(this.apiValue);

  /// Value sent / received by the API (`status=open`).
  final String apiValue;

  static SupportTicketStatus fromApi(String? value) {
    final normalized = value?.trim().toLowerCase() ?? '';
    return values.firstWhere(
      (status) => status.apiValue == normalized,
      orElse: () => SupportTicketStatus.open,
    );
  }

  /// Translation key of the customer-facing label.
  String get labelKey => 'support_ticket_status_$apiValue';

  /// (background, text) colours of the status pill.
  (Color, Color) get colors => switch (this) {
    open => (const Color(0xFFE6EBFF), const Color(0xFF2439C8)),
    underReview => (const Color(0xFFFFF4DB), const Color(0xFFB7791F)),
    inProgress => (const Color(0xFFFFF4DB), const Color(0xFFB7791F)),
    resolved => (const Color(0xFFDDF5E3), const Color(0xFF1E9E3A)),
    rejected => (const Color(0xFFFEE2E2), const Color(0xFFDC2626)),
    closed => (const Color(0xFFF1F1F1), const Color(0xFF5D5D5D)),
  };
}

/// One customer-visible update on a ticket.
class SupportTicketEvent {
  const SupportTicketEvent({
    required this.status,
    this.response,
    this.createdAt,
  });

  factory SupportTicketEvent.fromJson(Map<String, dynamic> json) =>
      SupportTicketEvent(
        status: SupportTicketStatus.fromApi(json['status']?.toString()),
        response: _text(json['response'] ?? json['remark']),
        createdAt: _date(json['createdAt']),
      );

  final SupportTicketStatus status;
  final String? response;
  final DateTime? createdAt;
}

class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.status,
    this.category,
    this.issueType,
    this.orderReference,
    this.description,
    this.response,
    this.attachmentUrls = const [],
    this.history = const [],
    this.firstResponseDueAt,
    this.createdAt,
    this.updatedAt,
    this.resolvedAt,
  });

  /// Reads `data` (or the object itself). The detail endpoint may return only
  /// `ticketId`, `status`, `response` and `history`.
  factory SupportTicket.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    final attachments = data['attachments'];
    final history = data['history'];
    return SupportTicket(
      id: _text(data['ticketId'] ?? data['id']) ?? '',
      status: SupportTicketStatus.fromApi(data['status']?.toString()),
      category: _text(data['category']),
      issueType: _text(data['issueType']),
      orderReference: _text(data['orderReference']),
      description: _text(data['description']),
      response: _text(data['response']),
      attachmentUrls: attachments is List
          ? [
              for (final item in attachments)
                if (item is Map && _text(item['url']) != null)
                  _text(item['url'])!
                else if (item is String && item.trim().isNotEmpty)
                  item.trim(),
            ]
          : const [],
      history: history is List
          ? [
              for (final item in history)
                if (item is Map)
                  SupportTicketEvent.fromJson(Map<String, dynamic>.from(item)),
            ]
          : const [],
      firstResponseDueAt: _date(data['firstResponseDueAt']),
      createdAt: _date(data['createdAt']),
      updatedAt: _date(data['updatedAt']),
      resolvedAt: _date(data['resolvedAt']),
    );
  }

  final String id;
  final SupportTicketStatus status;

  /// API category id, e.g. `bookings_orders`.
  final String? category;

  /// Issue slug, e.g. `booking_not_confirmed`.
  final String? issueType;
  final String? orderReference;
  final String? description;

  /// Latest customer-visible reply from support.
  final String? response;

  /// Protected attachment paths; load them with the customer bearer token.
  final List<String> attachmentUrls;
  final List<SupportTicketEvent> history;
  final DateTime? firstResponseDueAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? resolvedAt;

  /// Keeps fields the detail response leaves out from an earlier copy
  /// (list row or create response).
  SupportTicket mergedOver(SupportTicket? earlier) {
    if (earlier == null) return this;
    return SupportTicket(
      id: id.isEmpty ? earlier.id : id,
      status: status,
      category: category ?? earlier.category,
      issueType: issueType ?? earlier.issueType,
      orderReference: orderReference ?? earlier.orderReference,
      description: description ?? earlier.description,
      response: response ?? earlier.response,
      attachmentUrls: attachmentUrls.isEmpty
          ? earlier.attachmentUrls
          : attachmentUrls,
      history: history.isEmpty ? earlier.history : history,
      firstResponseDueAt: firstResponseDueAt ?? earlier.firstResponseDueAt,
      createdAt: createdAt ?? earlier.createdAt,
      updatedAt: updatedAt ?? earlier.updatedAt,
      resolvedAt: resolvedAt ?? earlier.resolvedAt,
    );
  }
}

String? _text(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty || text == 'null' ? null : text;
}

DateTime? _date(dynamic value) {
  final text = _text(value);
  return text == null ? null : DateTime.tryParse(text)?.toLocal();
}
