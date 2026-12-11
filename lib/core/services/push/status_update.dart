import 'dart:convert';

/// The stages of a delivery, in order. A progress bar fills up to the current
/// one.
enum DeliveryStage {
  booked,
  assigned,
  pickup,
  onTheWay,
  delivered;

  /// 1-based position, out of [DeliveryStage.values].
  int get step => index + 1;

  /// Translation key of the short stage name.
  String get labelKey => switch (this) {
    booked => 'push_stage_booked',
    assigned => 'push_stage_assigned',
    pickup => 'push_stage_pickup',
    onTheWay => 'push_stage_on_the_way',
    delivered => 'push_stage_delivered',
  };
}

/// One thing that happened to a booking, payment or support request, read from
/// a Socket.IO event or a push message.
///
/// The payloads are not documented, so parsing accepts common field names and
/// returns null for anything it cannot name.
class StatusUpdate {
  const StatusUpdate({
    required this.subject,
    required this.textKey,
    this.stage,
    this.status,
    this.replaces,
    this.etaMinutes,
    this.isEta = false,
    this.title,
    this.body,
    this.vehicleClass,
  });

  /// What the update is about (`trip-12`, `payment-12`, `support-7`). A newer
  /// update about the same subject replaces its notification.
  final String subject;

  /// Text is `push_<textKey>_title` / `push_<textKey>_body`.
  final String textKey;

  /// Set when the update moves a delivery along; shows the progress bar.
  final DeliveryStage? stage;

  /// The server's own status word, shown for a status the app has no text for.
  final String? status;

  /// An earlier subject for the same booking, whose notification this one
  /// takes over (the search for a load, once its trip exists).
  final String? replaces;

  final int? etaMinutes;

  /// A new arrival time only: it refreshes a notification already shown.
  final bool isEta;

  /// Wording sent by the server, used instead of the app's.
  final String? title;
  final String? body;

  /// Whether this update means the search for [loadId] is over.
  bool endsSearchFor(String loadId) {
    final load = 'load-$loadId';
    final over =
        (stage != null && stage != DeliveryStage.booked) ||
        textKey == 'cancelled' ||
        textKey == 'no_driver';
    if (subject == load || replaces == load) return over;
    // A push without the load id: only an acceptance is safe to act on.
    return replaces == null &&
        !subject.startsWith('load-') &&
        (textKey == 'driver_assigned' || textKey == 'match_assigned');
  }

  /// The booked vehicle, when the message names it.
  final String? vehicleClass;

  /// Two updates with the same signature say the same thing.
  String get signature => '$textKey|${status ?? ''}';

  StatusUpdate withText({String? title, String? body}) => StatusUpdate(
    subject: subject,
    textKey: textKey,
    stage: stage,
    status: status,
    replaces: replaces,
    etaMinutes: etaMinutes,
    isEta: isEta,
    title: title ?? this.title,
    body: body ?? this.body,
    vehicleClass: vehicleClass,
  );

  /// Reads [event] (`trip:status`, `payment.collected`, …; `:`, `.`, `_` and
  /// `-` are treated alike) with its [payload].
  static StatusUpdate? parse(String event, Object? payload) {
    final data = dataOf(payload);
    final name = _normalize(event);
    final tripId =
        _text(data['tripId']) ??
        _text(data['activeTripId']) ??
        _text(_map(data['trip'])?['id']);
    final bookingId = _text(data['bookingId']);
    final loadId = _text(data['loadId']);
    final id = tripId ?? bookingId ?? loadId;
    final delivery = tripId != null
        ? 'trip-$tripId'
        : bookingId != null
        ? 'booking-$bookingId'
        : loadId != null
        ? 'load-$loadId'
        : 'delivery';

    StatusUpdate update(
      String textKey, {
      String? subject,
      DeliveryStage? stage,
      String? status,
    }) => StatusUpdate(
      subject: subject ?? delivery,
      textKey: textKey,
      stage: stage,
      status: status,
      replaces: subject == null && tripId != null && loadId != null
          ? 'load-$loadId'
          : null,
      etaMinutes: _int(data['etaMinutes']),
      title: _text(data['title']),
      body: _text(data['body']),
      vehicleClass: _text(
        _map(data['vehicle'])?['vehicleClass'] ??
            _map(_map(data['trip'])?['vehicle'])?['vehicleClass'] ??
            data['vehicleClass'],
      ),
    );

    StatusUpdate? fromStatus() {
      final raw = _text(
        data['status'] ?? data['tripStatus'] ?? data['uiStatus'],
      );
      if (raw == null) return null;
      final known = _statuses[_normalize(raw)];
      if (known != null) return update(known.$1, stage: known.$2);
      return update(
        'status_changed',
        status: raw.replaceAll(RegExp(r'[_\-.:]+'), ' ').trim(),
      );
    }

    StatusUpdate payment(String textKey) =>
        update(textKey, subject: 'payment-${id ?? ''}');

    switch (name) {
      case 'booking.status':
      case 'trip.status':
      case 'shifting.status':
      case 'home.shifting.status':
        return fromStatus();
      case 'driver.assigned':
      case 'shifting.driver.assigned':
      case 'home.shifting.driver.assigned':
        return update('driver_assigned', stage: DeliveryStage.assigned);
      case 'home.shifting.searching.driver':
        return update('searching', stage: DeliveryStage.booked);
      case 'home.shifting.no.driver.found':
        return update('no_driver');
      case 'home.shifting.cancelled':
        return update('cancelled');
      case 'eta.update':
        final minutes = _minutesLeft(data);
        if (minutes == null || tripId == null) return null;
        return StatusUpdate(
          subject: delivery,
          textKey: 'eta',
          etaMinutes: minutes,
          isEta: true,
        );
      case 'payment.collected':
        return payment('payment_received');
      case 'payment.status':
        final status = _normalize(
          _text(data['status'] ?? data['paymentStatus']) ?? '',
        );
        return payment(
          const {
                'paid',
                'success',
                'successful',
                'collected',
                'received',
                'captured',
                'completed',
              }.contains(status)
              ? 'payment_received'
              : const {'failed', 'failure', 'declined'}.contains(status)
              ? 'payment_failed'
              : 'payment_update',
        );
      case 'pod.uploaded':
        return update('pod_uploaded', subject: 'pod-${id ?? ''}');
      case 'trip.next.activated':
        return update('next_trip');
      case 'pickup.otp':
        return update('pickup_otp', subject: 'pickup-otp-${id ?? ''}');
      case 'delivery.otp':
        return update('delivery_otp', subject: 'delivery-otp-${id ?? ''}');
      case 'match.assigned':
        return update('match_assigned', stage: DeliveryStage.assigned);
      case 'trip.starting.soon':
      case 'trip.reminder':
        // 30 minutes before a scheduled pickup (backend event, see the
        // reference). Same subject as the trip, so it replaces earlier text.
        return update('trip_starting_soon', stage: DeliveryStage.assigned);
      case 'pool.match.found':
        return update('pool_match', subject: 'pool-${id ?? ''}');
      case 'pool.confirmed':
        return update('pool_confirmed', subject: 'pool-${id ?? ''}');
      case 'flex.matched':
      case 'flex.pair.changed':
      case 'flex.send.now':
      case 'flex.hold.started':
      case 'flex.window.expired':
        return update(
          name.replaceAll('.', '_'),
          subject: 'flex-${id ?? _text(data['flexId']) ?? ''}',
        );
      case 'labour.booking.update':
        return update('labour_update', subject: 'labour-${id ?? ''}');
      case 'support.ticket.updated':
        final ticket =
            _text(data['ticketId']) ??
            _text(_map(data['ticket'])?['id']) ??
            _text(data['id']);
        return update('support_updated', subject: 'support-${ticket ?? ''}');
    }
    return null;
  }

  /// Reads a push message's `data`. The event name comes from `event`,
  /// `eventType`, `type` or `notificationType`; a booking message with only a
  /// status is read as a status change.
  static StatusUpdate? fromPush(Map<String, dynamic> raw) {
    final data = dataOf(raw);
    final event = _text(
      data['event'] ??
          data['eventType'] ??
          data['type'] ??
          data['notificationType'],
    );
    final update = event == null ? null : parse(event, data);
    if (update != null) return update;
    final aboutDelivery =
        event == null ||
        RegExp(
          'trip|booking|shipment|delivery|driver',
        ).hasMatch(event.toLowerCase());
    final hasBooking =
        data['tripId'] != null ||
        data['bookingId'] != null ||
        data['loadId'] != null;
    return aboutDelivery && hasBooking ? parse('trip.status', data) : null;
  }

  /// The fields of [payload], including those nested under `data` or
  /// `payload` (push values arrive as JSON text).
  static Map<String, dynamic> dataOf(Object? payload) {
    final outer = _map(payload) ?? const <String, dynamic>{};
    return {...outer, ...?_map(outer['payload']), ...?_map(outer['data'])};
  }

  static const _statuses = <String, (String, DeliveryStage?)>{
    'searching': ('searching', DeliveryStage.booked),
    'searching.driver': ('searching', DeliveryStage.booked),
    'booked': ('searching', DeliveryStage.booked),
    'queued': ('searching', DeliveryStage.booked),
    'accepted': ('driver_assigned', DeliveryStage.assigned),
    'assigned': ('driver_assigned', DeliveryStage.assigned),
    'driver.assigned': ('driver_assigned', DeliveryStage.assigned),
    'driver.arriving': ('driver_arriving', DeliveryStage.assigned),
    'arriving.pickup': ('driver_arriving', DeliveryStage.assigned),
    'arrived': ('arrived_pickup', DeliveryStage.pickup),
    'at.pickup': ('arrived_pickup', DeliveryStage.pickup),
    'arrived.at.pickup': ('arrived_pickup', DeliveryStage.pickup),
    'loading': ('loading', DeliveryStage.pickup),
    'picked.up': ('picked_up', DeliveryStage.onTheWay),
    'in.transit': ('in_transit', DeliveryStage.onTheWay),
    'at.stop': ('at_stop', DeliveryStage.onTheWay),
    'reached.destination': ('reached_drop', DeliveryStage.onTheWay),
    'arrived.at.drop': ('reached_drop', DeliveryStage.onTheWay),
    'at.drop': ('reached_drop', DeliveryStage.onTheWay),
    'unloading': ('unloading', DeliveryStage.onTheWay),
    'delivered': ('delivered', DeliveryStage.delivered),
    'completed': ('delivered', DeliveryStage.delivered),
    'cancelled': ('cancelled', null),
    'canceled': ('cancelled', null),
    'no.driver.found': ('no_driver', null),
  };

  static String _normalize(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'[:._\-\s]+'), '.');

  static Map<String, dynamic>? _map(Object? value) {
    var source = value;
    if (source is String && source.trimLeft().startsWith('{')) {
      try {
        source = jsonDecode(source);
      } on FormatException {
        return null;
      }
    }
    return source is Map
        ? source.map((key, item) => MapEntry(key.toString(), item))
        : null;
  }

  static String? _text(Object? value) {
    if (value == null || value is Map || value is List) return null;
    final text = value.toString().trim();
    return text.isEmpty || text == 'null' ? null : text;
  }

  static int? _int(Object? value) =>
      value is num ? value.round() : int.tryParse('${value ?? ''}');

  static int? _minutesLeft(Map<String, dynamic> data) {
    final minutes = _int(data['etaMinutes']);
    if (minutes != null) return minutes < 0 ? 0 : minutes;
    final arrival = DateTime.tryParse('${data['estimatedArrivalAt'] ?? ''}');
    if (arrival == null) return null;
    final left = arrival.difference(DateTime.now()).inMinutes;
    return left < 0 ? 0 : left;
  }
}
