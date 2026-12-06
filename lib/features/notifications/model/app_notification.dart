import '../../../core/services/push/status_update.dart';

/// Filter tabs on My Notifications, in display order.
enum NotificationCategory { shipment, wallet, promotion, update }

/// One step of a shipment notification's progress row
/// (e.g. Submitted ✓, In Review ✓, Resolution, Cancel).
class NotificationStep {
  const NotificationStep(this.label, {required this.done, this.isKey = false});

  final String label;
  final bool done;

  /// [label] is a translation key rather than the server's own words.
  final bool isKey;
}

/// An in-app notification from `GET /api/v2/notifications`.
///
/// The response shape is not documented in Swagger, so parsing is tolerant:
/// common aliases are read and anything missing falls back to a safe value.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    this.createdAt,
    this.isRead = false,
    this.promoCode,
    this.steps = const [],
    this.data = const {},
  });

  final String id;
  final NotificationCategory category;
  final String title;
  final String body;
  final DateTime? createdAt;
  final bool isRead;

  /// Promotion code highlighted inside [body] (e.g. MOVE15).
  final String? promoCode;

  /// Progress steps shown under a shipment notification; empty hides the row.
  final List<NotificationStep> steps;

  /// The server's `data` (plus its `type`), which says which screen a tap
  /// opens: `tripId`, `ticketId`, `loadId`.
  final Map<String, dynamic> data;

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    category: category,
    title: title,
    body: body,
    createdAt: createdAt,
    isRead: isRead ?? this.isRead,
    promoCode: promoCode,
    steps: steps,
    data: data,
  );

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final data = _map(json['data'] ?? json['payload'] ?? json['meta']);
    String text(List<Object?> values) {
      for (final value in values) {
        final s = value?.toString().trim() ?? '';
        if (s.isNotEmpty && s != 'null') return s;
      }
      return '';
    }

    final body = text([json['body'], json['message'], json['description']]);
    final category = categoryFrom(
      text([json['category'], json['type'], data['category'], data['type']]),
    );
    final code = text([
      data['promoCode'],
      data['code'],
      data['couponCode'],
      json['promoCode'],
    ]);
    final steps = _steps(data['steps'] ?? json['steps'], data, json);
    return AppNotification(
      id: text([json['id'], json['_id'], json['notificationId']]),
      category: category,
      title: text([json['title'], json['heading'], json['subject']]),
      body: body,
      createdAt: DateTime.tryParse(
        text([json['createdAt'], json['sentAt'], json['timestamp']]),
      )?.toLocal(),
      isRead: _isRead(json),
      promoCode: code.isNotEmpty
          ? code
          : category == NotificationCategory.promotion
          ? _codeIn(body)
          : null,
      steps: steps.isNotEmpty ? steps : _deliverySteps(json, data),
      data: {
        ...data,
        'type': text([json['type'], data['type'], data['event']]),
        if (data['tripId'] == null && json['tripId'] != null)
          'tripId': json['tripId'],
        if (data['ticketId'] == null && json['ticketId'] != null)
          'ticketId': json['ticketId'],
        if (data['loadId'] == null && json['loadId'] != null)
          'loadId': json['loadId'],
      },
    );
  }

  /// Maps a backend `type`/`category` string to a filter tab.
  static NotificationCategory categoryFrom(String raw) {
    final type = raw.toLowerCase();
    bool has(List<String> words) => words.any(type.contains);
    if (has(['wallet', 'cashback', 'refund', 'payment', 'payout'])) {
      return NotificationCategory.wallet;
    }
    if (has(['promo', 'offer', 'coupon', 'marketing', 'discount'])) {
      return NotificationCategory.promotion;
    }
    if (has([
      'ship',
      'trip',
      'load',
      'order',
      'booking',
      'deliver',
      'driver',
      'dispute',
      'pickup',
      'shifting',
    ])) {
      return NotificationCategory.shipment;
    }
    return NotificationCategory.update;
  }

  /// The five delivery stages, filled up to the one this notification is
  /// about; empty when it is not about a delivery's progress.
  static List<NotificationStep> _deliverySteps(
    Map<String, dynamic> json,
    Map<String, dynamic> data,
  ) {
    final stage = StatusUpdate.fromPush({
      ...data,
      'type': data['event'] ?? data['type'] ?? json['type'],
    })?.stage;
    if (stage == null) return const [];
    return [
      for (final step in DeliveryStage.values)
        NotificationStep(
          step.labelKey,
          done: step.index <= stage.index,
          isKey: true,
        ),
    ];
  }

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};

  static bool _isRead(Map<String, dynamic> json) {
    for (final key in const ['isRead', 'read', 'seen']) {
      final value = json[key];
      if (value is bool) return value;
      if (value is String) return value.toLowerCase() == 'true';
    }
    final readAt = json['readAt'];
    return readAt != null && readAt.toString().isNotEmpty;
  }

  /// "Use code: MOVE15" → MOVE15.
  static String? _codeIn(String body) => RegExp(
    r'code[:\s]+([A-Z0-9]{3,})',
    caseSensitive: false,
  ).firstMatch(body)?.group(1);

  static List<NotificationStep> _steps(
    Object? raw,
    Map<String, dynamic> data,
    Map<String, dynamic> json,
  ) {
    if (raw is! List || raw.isEmpty) return const [];
    final current = int.tryParse(
      '${data['currentStep'] ?? json['currentStep'] ?? data['stepIndex'] ?? ''}',
    );
    final steps = <NotificationStep>[];
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is Map) {
        final label = (item['label'] ?? item['title'] ?? item['name'] ?? '')
            .toString();
        final done = item['done'] ?? item['completed'] ?? item['isCompleted'];
        steps.add(
          NotificationStep(
            label,
            done: done is bool ? done : (current != null && i <= current),
          ),
        );
      } else {
        steps.add(
          NotificationStep('$item', done: current != null && i <= current),
        );
      }
    }
    return steps;
  }
}
