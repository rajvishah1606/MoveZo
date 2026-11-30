import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/push/push_texts.dart';
import 'package:movezo/core/services/push/status_notifier.dart';
import 'package:movezo/core/services/push/status_update.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/notifications/model/app_notification.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Display implements NotificationDisplay {
  final shown = <PhoneNotification>[];
  final cancelled = <int>[];
  var clearedAll = false;
  final refreshed = <PhoneNotification>[];

  @override
  Future<void> refresh(PhoneNotification notification) async =>
      refreshed.add(notification);

  @override
  Future<void> stopProgress() async {}

  @override
  Future<void> show(PhoneNotification notification) async =>
      shown.add(notification);

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> cancelAll() async => clearedAll = true;
}

Map<String, dynamic> _translations(String language) =>
    jsonDecode(File('assets/translations/$language.json').readAsStringSync())
        as Map<String, dynamic>;

/// Every event the backend publishes to the customer, with a typical payload.
const _events = <String, Map<String, Object?>>{
  'driver:assigned': {'tripId': 1},
  'trip:status': {'tripId': 1, 'status': 'in_transit'},
  'eta:update': {'tripId': 1, 'etaMinutes': 5},
  'payment:status': {'tripId': 1, 'status': 'failed'},
  'payment.collected': {'tripId': 1},
  'pod:uploaded': {'tripId': 1},
  'trip:next_activated': {'tripId': 2},
  'pickup:otp': {'tripId': 1},
  'delivery:otp': {'tripId': 1},
  'match:assigned': {'loadId': 'L1'},
  'pool:match:found': {'loadId': 'L1'},
  'pool:confirmed': {'loadId': 'L1'},
  'flex.matched': {'loadId': 'L1'},
  'flex.pair_changed': {'loadId': 'L1'},
  'flex.send_now': {'loadId': 'L1'},
  'flex.hold_started': {'loadId': 'L1'},
  'flex.window_expired': {'loadId': 'L1'},
  'labour:booking:update': {'bookingId': 'B1'},
  'shifting:driver_assigned': {'bookingId': 'B1'},
  'home-shifting:status': {'bookingId': 'B1', 'status': 'loading'},
  'support:ticket_updated': {'ticketId': 7},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Display display;
  late StatusNotifier notifier;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'session',
    });
    display = _Display();
    notifier = StatusNotifier(
      display: display,
      texts: () async => PushTexts(_translations('en')),
    );
  });

  Future<void> trip(String status, {int tripId = 12}) =>
      notifier.socketEvent('trip:status', {'tripId': tripId, 'status': status});

  test('every event has wording in every language', () {
    final keys = <String>{'push_eta_suffix', 'push_step'};
    for (final stage in DeliveryStage.values) {
      keys.add(stage.labelKey);
    }
    final updates = [
      for (final entry in _events.entries)
        StatusUpdate.parse(entry.key, entry.value)!,
      for (final status in const [
        'searching_driver',
        'assigned',
        'driver_arriving',
        'arrived',
        'loading',
        'picked_up',
        'in_transit',
        'at_stop',
        'reached_destination',
        'unloading',
        'delivered',
        'cancelled',
        'no_driver_found',
        'something_new',
      ])
        StatusUpdate.parse('trip:status', {'tripId': 1, 'status': status})!,
      for (final status in const ['paid', 'pending'])
        StatusUpdate.parse('payment:status', {'status': status})!,
    ];
    for (final update in updates.where((u) => !u.isEta)) {
      keys
        ..add('push_${update.textKey}_title')
        ..add('push_${update.textKey}_body');
    }
    for (final language in const ['en', 'hi', 'gu']) {
      final values = _translations(language);
      expect(
        keys.where((key) => !values.containsKey(key)),
        isEmpty,
        reason: language,
      );
    }
  });

  test('a delivery keeps one notification and fills its progress', () async {
    await notifier.socketEvent('driver:assigned', {'tripId': 12});
    await trip('arrived');
    await trip('in_transit');
    await trip('completed');

    expect(display.shown.map((n) => n.id).toSet(), hasLength(1));
    expect(display.shown.map((n) => n.step), [2, 3, 4, 5]);
    expect(display.shown.map((n) => n.steps).toSet(), {5});
    expect(display.shown.last.title, 'Delivered');
    expect(display.shown.last.stepLabel, 'Step 5 of 5 · Delivered');
  });

  test('the same change from two sources alerts once', () async {
    await notifier.socketEvent('driver:assigned', {'tripId': 12});
    await trip('assigned');
    await notifier.pushMessage({
      'type': 'trip_status',
      'tripId': '12',
      'status': 'driver_assigned',
    });
    await notifier.socketEvent('payment:status', {
      'tripId': 12,
      'status': 'paid',
    });
    await notifier.socketEvent('payment.collected', {'tripId': 12});

    expect(display.shown.map((n) => n.title), [
      'Driver assigned',
      'Payment received',
    ]);
    expect(notifier.arrivals.value, 2);
  });

  test('a late event does not move a delivery backwards', () async {
    await trip('in_transit');
    await trip('arrived');

    expect(display.shown, hasLength(1));
  });

  test('a new arrival time refreshes quietly, only for a shown trip', () async {
    await notifier.socketEvent('eta:update', {'tripId': 12, 'etaMinutes': 9});
    expect(display.shown, isEmpty);

    await trip('in_transit');
    await notifier.socketEvent('eta:update', {'tripId': 12, 'etaMinutes': 4});
    await notifier.socketEvent('eta:update', {'tripId': 12, 'etaMinutes': 4});

    expect(display.shown, hasLength(2));
    expect(display.shown.last.quiet, isTrue);
    expect(display.shown.last.body, endsWith('Arriving in about 4 min.'));
    expect(notifier.arrivals.value, 1);
  });

  test('the trip takes over the notification of its search', () async {
    await notifier.socketEvent('booking:status', {
      'loadId': 'L1',
      'status': 'searching_driver',
    });
    await notifier.socketEvent('driver:assigned', {
      'loadId': 'L1',
      'tripId': 12,
    });

    expect(display.cancelled, [StatusNotifier.idFor('load-L1')]);
    expect(display.shown.last.id, StatusNotifier.idFor('trip-12'));
  });

  test('push data is read, with the server wording first', () async {
    await notifier.pushMessage({
      'event': 'trip:status',
      'data': jsonEncode({'tripId': 3, 'status': 'picked_up'}),
    }, title: 'MH01 picked up');

    expect(display.shown.single.title, 'MH01 picked up');
    expect(display.shown.single.body, 'Your goods are on board.');
    expect(display.shown.single.step, 4);
  });

  test('a message the phone already shows replaces our copy', () async {
    await trip('arrived');
    await notifier.pushMessage({
      'type': 'trip:status',
      'tripId': '12',
      'status': 'arrived',
    }, shownBySystem: true);
    await trip('arrived');

    expect(display.shown, hasLength(1));
    expect(display.cancelled, [StatusNotifier.idFor('trip-12')]);
  });

  test('a message the phone shows still moves the progress along', () async {
    await notifier.pushMessage(
      {'type': 'trip:status', 'tripId': '12', 'status': 'in_transit'},
      title: 'On the way',
      shownBySystem: true,
    );

    expect(display.shown, isEmpty);
    expect(display.refreshed.single.step, 4);
    expect(display.refreshed.single.subject, 'trip-12');
    expect(display.refreshed.single.stageLabels, hasLength(5));
  });

  test('only a stopped delivery ends its progress', () async {
    await trip('in_transit');
    await trip('cancelled');

    expect(display.shown.map((n) => n.endsProgress), [false, true]);
  });

  test('other messages are shown as sent', () async {
    await notifier.pushMessage(
      {'type': 'promotion'},
      title: '20% off',
      body: 'Today only.',
      messageId: 'm1',
    );
    await notifier.pushMessage({'type': 'promotion'});

    expect(display.shown.single.title, '20% off');
    expect(display.shown.single.step, isNull);
  });

  test('nothing is shown when notifications are off', () async {
    await AppPreferences.setPushNotificationsEnabled(false);
    await trip('in_transit');
    await notifier.pushMessage(const {}, title: 'Hello');

    expect(display.shown, isEmpty);
  });

  test('nothing is shown when signed out, and sign-out clears', () async {
    SharedPreferences.setMockInitialValues({});
    await trip('in_transit');
    await notifier.clear();

    expect(display.shown, isEmpty);
    expect(display.clearedAll, isTrue);
  });

  test('a failed notification does not stop the next one', () async {
    var fail = true;
    final flaky = StatusNotifier(
      display: display,
      texts: () async {
        if (fail) {
          fail = false;
          throw StateError('no translations');
        }
        return PushTexts(_translations('en'));
      },
    );
    await flaky.socketEvent('driver:assigned', {'tripId': 1});
    await flaky.socketEvent('pod:uploaded', {'tripId': 1});

    expect(display.shown.single.title, 'Proof of delivery ready');
  });

  test('wording follows the chosen language', () async {
    SharedPreferences.setMockInitialValues({'locale': 'hi'});
    final texts = await PushTexts.load();

    expect(
      texts.text('push_delivered_title'),
      _translations('hi')['push_delivered_title'],
    );
  });

  test(
    'a change found by polling notifies, the first snapshot does not',
    () async {
      final previous = StatusNotifier.instance;
      StatusNotifier.instance = notifier;
      addTearDown(() => StatusNotifier.instance = previous);
      final provider = FindingDriverProvider();
      addTearDown(provider.dispose);
      Future<void> poll(String status) async {
        provider.applyTripSnapshot({'id': 12, 'status': status});
        await notifier.socketEvent('trip:location', const {});
      }

      await poll('driver_arriving');
      expect(display.shown, isEmpty);

      await poll('arrived');
      await poll('arrived');
      await poll('in_transit');

      expect(display.shown.map((n) => n.title), [
        'Driver at pickup',
        'On the way',
      ]);
    },
  );

  test('My Notifications shows delivery progress from the status', () {
    final item = AppNotification.fromJson({
      'id': 'n1',
      'type': 'trip_status',
      'data': {'tripId': 1, 'status': 'picked_up'},
    });
    expect(item.steps.map((s) => s.done), [true, true, true, true, false]);
    expect(item.steps.every((s) => s.isKey), isTrue);

    final promo = AppNotification.fromJson({'id': 'n2', 'type': 'promotion'});
    expect(promo.steps, isEmpty);
  });
}
