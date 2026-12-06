import 'status_update.dart';

/// Where a tapped notification should go.
enum NotificationKind {
  /// A trip (status, OTP, ETA, payment, proof of delivery): its live tracking
  /// or trip details.
  trip,

  /// A support ticket update: the ticket's detail screen.
  support,

  /// A booking that has no trip yet (searching for a driver).
  load,

  /// A whole dashboard tab (Home 0, My Orders 1, Support 2, Profile 3), for a
  /// notification that names no trip, ticket or booking.
  tab,

  /// Nothing specific: My Notifications.
  none,
}

class NotificationTarget {
  const NotificationTarget(
    this.kind, {
    this.tripId,
    this.ticketId,
    this.loadId,
    this.tab,
  });

  static const none = NotificationTarget(NotificationKind.none);

  /// Dashboard tab indexes.
  static const homeTab = 0;
  static const ordersTab = 1;
  static const supportTab = 2;

  final int? tab;

  final NotificationKind kind;
  final int? tripId;
  final String? ticketId;
  final String? loadId;

  /// Reads a push message's `data` (or an inbox notification's `data`). Push
  /// values arrive as text and may be nested under `data` / `payload`.
  /// A support ticket wins, then a trip, then a load.
  factory NotificationTarget.fromData(Map<String, dynamic>? raw) {
    if (raw == null || raw.isEmpty) return none;
    final data = StatusUpdate.dataOf(raw);
    String? text(Object? v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty || s == 'null' ? null : s;
    }

    Map<String, dynamic>? map(Object? v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;

    final type =
        (text(data['event']) ??
                text(data['eventType']) ??
                text(data['type']) ??
                text(data['notificationType']) ??
                text(data['category']) ??
                '')
            .toLowerCase();

    final ticket =
        text(data['ticketId']) ??
        text(map(data['ticket'])?['id']) ??
        (type.contains('support') ? text(data['id']) : null);
    if (ticket != null) {
      return NotificationTarget(NotificationKind.support, ticketId: ticket);
    }

    final trip = int.tryParse(
      text(data['tripId']) ??
          text(data['activeTripId']) ??
          text(map(data['trip'])?['id']) ??
          '',
    );
    if (trip != null) {
      return NotificationTarget(NotificationKind.trip, tripId: trip);
    }

    final load = text(data['loadId']) ?? text(data['bookingId']);
    if (load != null) {
      return NotificationTarget(NotificationKind.load, loadId: load);
    }
    return _byType(type);
  }

  /// A notification with no ID still goes to the screen for its kind: offers
  /// to Home, anything about an order, payment or delivery to My Orders, and
  /// support to the Support tab. Anything else stays on My Notifications.
  static NotificationTarget _byType(String type) {
    bool has(List<String> words) => words.any(type.contains);
    if (has(['support', 'ticket', 'help'])) {
      return const NotificationTarget(NotificationKind.tab, tab: supportTab);
    }
    if (has(['promo', 'offer', 'coupon', 'marketing', 'discount', 'reward'])) {
      return const NotificationTarget(NotificationKind.tab, tab: homeTab);
    }
    if (has([
      'wallet',
      'cashback',
      'refund',
      'payment',
      'payout',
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
      'flex',
      'pool',
      'labour',
      'arrived',
      'assigned',
      'transit',
      'otp',
    ])) {
      return const NotificationTarget(NotificationKind.tab, tab: ordersTab);
    }
    return none;
  }

  /// Reads a status-update subject (`trip-12`, `payment-12`, `pod-12`,
  /// `pickup-otp-12`, `delivery-otp-12`, `support-7`, `load-<id>`,
  /// `booking-<id>`), which local notifications carry as their payload.
  factory NotificationTarget.fromSubject(String? subject) {
    final value = subject?.trim() ?? '';
    // IDs (ticket and load IDs are UUIDs) contain "-", so match the known
    // prefixes instead of splitting on the last dash.
    String? after(String prefix) {
      if (!value.startsWith(prefix)) return null;
      final rest = value.substring(prefix.length);
      return rest.isEmpty ? null : rest;
    }

    final ticket = after('support-');
    if (ticket != null) {
      return NotificationTarget(NotificationKind.support, ticketId: ticket);
    }
    for (final prefix in const [
      'pickup-otp-',
      'delivery-otp-',
      'payment-',
      'trip-',
      'pod-',
    ]) {
      final rest = after(prefix);
      if (rest == null) continue;
      final id = int.tryParse(rest);
      return id == null
          ? none
          : NotificationTarget(NotificationKind.trip, tripId: id);
    }
    final load = after('load-') ?? after('booking-');
    if (load != null) {
      return NotificationTarget(NotificationKind.load, loadId: load);
    }
    // Flex, pool and labour updates have no screen of their own: My Orders.
    for (final prefix in const ['flex-', 'pool-', 'labour-']) {
      if (value.startsWith(prefix)) {
        return const NotificationTarget(NotificationKind.tab, tab: ordersTab);
      }
    }
    return none;
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationTarget &&
      other.kind == kind &&
      other.tripId == tripId &&
      other.ticketId == ticketId &&
      other.loadId == loadId &&
      other.tab == tab;

  @override
  int get hashCode => Object.hash(kind, tripId, ticketId, loadId, tab);
}
