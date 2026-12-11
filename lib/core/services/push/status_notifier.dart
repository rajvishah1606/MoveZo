import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../utils/app_logger.dart';
import '../shared_preferences.dart';
import 'delivery_vehicle.dart';
import 'push_texts.dart';
import 'status_update.dart';

/// A notification ready to be put in the phone's notification bar.
class PhoneNotification {
  const PhoneNotification({
    required this.id,
    required this.title,
    required this.body,
    this.step,
    this.steps = 0,
    this.stepLabel,
    this.stageLabels = const [],
    this.quiet = false,
    this.subject,
    this.replaces,
    this.endsProgress = false,
    this.ongoing = false,
    this.vehicleClass,
  });

  final int id;
  final String title;
  final String body;

  /// Progress through a delivery, `step` of `steps`; null shows no bar.
  final int? step;
  final int steps;

  /// "Step 2 of 5 · Driver assigned".
  final String? stepLabel;

  /// Short name of every stage, in order.
  final List<String> stageLabels;

  /// Refreshes the notification without alerting again.
  final bool quiet;

  /// What a status update is about (`trip-12`); null for other messages.
  final String? subject;

  /// An earlier subject for the same booking.
  final String? replaces;

  /// The delivery stopped (cancelled, no driver), so its progress goes away.
  final bool endsProgress;

  /// A silent status that stays up while something is still under way (the
  /// search for a driver).
  final bool ongoing;

  /// Picks the vehicle picture on the delivery card; null shows none.
  final String? vehicleClass;
}

/// Puts notifications on the phone.
abstract class NotificationDisplay {
  Future<void> show(PhoneNotification notification);

  /// The phone already shows this message itself; only bring a progress
  /// display that outlives notifications (the iOS Live Activity) up to date.
  Future<void> refresh(PhoneNotification notification);
  Future<void> cancel(int id);

  /// Removes one delivery's progress display.
  Future<void> endProgress(PhoneNotification notification);

  /// Removes every progress display, leaving notifications in place.
  Future<void> stopProgress();
  Future<void> cancelAll();
}

/// Turns booking, payment and support events into phone notifications.
///
/// The same change can arrive from both sockets and as a push message, so a
/// subject's notification is replaced rather than repeated, and an update that
/// says nothing new is dropped. Nothing is shown when signed out or when the
/// customer switched notifications off.
class StatusNotifier {
  StatusNotifier({this.display, Future<PushTexts> Function()? texts})
    : _texts = texts ?? PushTexts.load;

  /// The app-wide instance. Replace it at startup with one that has a
  /// [display]; until then nothing is shown.
  static StatusNotifier instance = StatusNotifier();

  final NotificationDisplay? display;
  final Future<PushTexts> Function() _texts;

  /// Goes up whenever something new happened, so My Notifications can reload.
  final ValueNotifier<int> arrivals = ValueNotifier(0);

  /// The last update of each subject.
  final _latest = <String, StatusUpdate>{};

  /// Updates are applied one at a time, in order of arrival.
  Future<void> _queue = Future.value();

  Future<void> socketEvent(String event, Object? payload) => _enqueue(() async {
    final update = StatusUpdate.parse(event, payload);
    if (update != null) await _apply(update);
  });

  /// The status shown while a driver is searched for, so it can be seen with
  /// the app in the background or closed.
  static final searchStatusId = idFor('driver-search');
  static const _searchKey = 'driver_search_status_load';

  Future<void> showSearch(String loadId) => _enqueue(() async {
    if (!await _signedIn()) return;
    if (!await AppPreferences.getPushNotificationsEnabled()) return;
    final subject = 'load-$loadId';
    await (await SharedPreferences.getInstance()).setString(_searchKey, loadId);
    // Takes the place of the one-off "finding your driver" notification.
    _latest[subject] = StatusUpdate(
      subject: subject,
      textKey: 'searching',
      stage: DeliveryStage.booked,
    );
    await display?.cancel(idFor(subject));
    final texts = await _texts();
    const stage = DeliveryStage.booked;
    final vehicleClass = await DeliveryVehicle.classFor([subject]);
    await display?.show(
      PhoneNotification(
        id: searchStatusId,
        subject: subject,
        title: texts.text('push_still_searching_title'),
        body: texts.text('push_still_searching_body'),
        step: stage.step,
        steps: DeliveryStage.values.length,
        stepLabel: texts.text('push_step', [
          '${stage.step}',
          '${DeliveryStage.values.length}',
          texts.text(stage.labelKey),
        ]),
        stageLabels: [
          for (final s in DeliveryStage.values) texts.text(s.labelKey),
        ],
        quiet: true,
        ongoing: true,
        vehicleClass: vehicleClass,
      ),
    );
  });

  /// The search is over. With [assigned] the delivery's progress carries on.
  Future<void> endSearch({bool assigned = false}) =>
      _enqueue(() => _endSearch(assigned: assigned));

  Future<void> _endSearch({required bool assigned}) async {
    final preferences = await SharedPreferences.getInstance();
    final loadId = preferences.getString(_searchKey);
    if (loadId == null) return;
    await preferences.remove(_searchKey);
    await display?.cancel(searchStatusId);
    if (assigned) return;
    await display?.endProgress(
      PhoneNotification(
        id: searchStatusId,
        subject: 'load-$loadId',
        title: '',
        body: '',
      ),
    );
  }

  /// Takes the search status down when [update] ends that search.
  Future<void> endSearchFor(StatusUpdate update) =>
      _enqueue(() => _endSearchFor(update));

  Future<void> _endSearchFor(StatusUpdate update) async {
    final preferences = await SharedPreferences.getInstance();
    // The search may have been started by the app's other isolate.
    await preferences.reload();
    final loadId = preferences.getString(_searchKey);
    if (loadId == null || !update.endsSearchFor(loadId)) return;
    await _endSearch(assigned: update.stage != null);
  }

  /// A push message. [shownBySystem] means the phone already shows it, so it
  /// is only noted; otherwise it is shown here.
  Future<void> pushMessage(
    Map<String, dynamic> data, {
    String? title,
    String? body,
    String? messageId,
    bool shownBySystem = false,
  }) => _enqueue(() async {
    final update = StatusUpdate.fromPush(
      data,
    )?.withText(title: title, body: body);
    if (update != null) {
      return _apply(update, shownBySystem: shownBySystem);
    }
    if (!await _signedIn()) return;
    arrivals.value++;
    final fields = StatusUpdate.dataOf(data);
    final heading = title ?? fields['title']?.toString() ?? '';
    final text = body ?? fields['body']?.toString() ?? '';
    if (shownBySystem || (heading.isEmpty && text.isEmpty)) return;
    if (!await AppPreferences.getPushNotificationsEnabled()) return;
    await display?.show(
      PhoneNotification(
        id: idFor(messageId ?? '$heading$text'),
        title: heading,
        body: text,
      ),
    );
  });

  /// Call on sign-out: removes the signed-out customer's notifications.
  Future<void> clear() => _enqueue(() async {
    _latest.clear();
    await (await SharedPreferences.getInstance()).remove(_searchKey);
    await display?.cancelAll();
  });

  /// Call when notifications are switched off: removes progress displays that
  /// would otherwise stay at their last stage.
  Future<void> stopProgress() => _enqueue(() async {
    await _endSearch(assigned: false);
    await display?.stopProgress();
  });

  /// The same number for the same subject everywhere, including the separate
  /// isolate that handles background messages (32-bit FNV-1a).
  static int idFor(String subject) {
    var hash = 0x811c9dc5;
    for (final unit in subject.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }

  Future<void> _enqueue(Future<void> Function() task) =>
      _queue = _queue.then((_) => task()).catchError((Object error) {
        AppLogger.pretty('Status notification failed', '$error');
      });

  Future<bool> _signedIn() async {
    // Another isolate may have signed the customer out.
    await (await SharedPreferences.getInstance()).reload();
    final session = await AppPreferences.getAccessToken();
    return session != null && session.isNotEmpty;
  }

  Future<void> _apply(StatusUpdate update, {bool shownBySystem = false}) async {
    if (!await _signedIn()) return;
    await _endSearchFor(update);
    final previous = _latest[update.subject];

    if (update.isEta) {
      // Only a delivery that is still under way gets a newer arrival time.
      final stage = previous?.stage;
      if (previous == null ||
          stage == null ||
          stage == DeliveryStage.delivered ||
          previous.etaMinutes == update.etaMinutes) {
        return;
      }
      final refreshed = StatusUpdate(
        subject: previous.subject,
        textKey: previous.textKey,
        stage: stage,
        status: previous.status,
        etaMinutes: update.etaMinutes,
        title: previous.title,
        body: previous.body,
      );
      _latest[update.subject] = refreshed;
      return _show(refreshed, quiet: true);
    }

    final replaced = update.replaces;
    final earlier = replaced == null ? null : _latest.remove(replaced);
    if (replaced != null && earlier != null) {
      await display?.cancel(idFor(replaced));
    }

    final stage = update.stage;
    final previousStage = previous?.stage;
    // A late event must not move a delivery backwards.
    if (stage != null &&
        previousStage != null &&
        stage.index < previousStage.index) {
      return;
    }
    final repeated = previous?.signature == update.signature;
    _latest[update.subject] = update;
    if (shownBySystem) {
      // Drop our own copy so the customer sees the message once.
      await display?.cancel(idFor(update.subject));
      if (repeated) return;
      arrivals.value++;
      return _show(update, shownBySystem: true);
    }
    if (repeated) return;
    arrivals.value++;
    await _show(update);
  }

  Future<void> _show(
    StatusUpdate update, {
    bool quiet = false,
    bool shownBySystem = false,
  }) async {
    final target = display;
    if (target == null) return;
    if (!await AppPreferences.getPushNotificationsEnabled()) return;
    final texts = await _texts();
    final args = [if (update.status != null) update.status!];
    var body = update.body ?? texts.text('push_${update.textKey}_body', args);
    final minutes = update.etaMinutes;
    final stage = update.stage;
    if (minutes != null && stage != null && stage != DeliveryStage.delivered) {
      body = '$body ${texts.text('push_eta_suffix', ['$minutes'])}';
    }
    final subjects = [update.subject, update.replaces];
    await DeliveryVehicle.remember(update.vehicleClass, subjects);
    final vehicleClass =
        update.vehicleClass ?? await DeliveryVehicle.classFor(subjects);
    // A load's vehicle carries over to the trip it becomes.
    await DeliveryVehicle.remember(vehicleClass, [update.subject]);
    final notification = PhoneNotification(
      vehicleClass: vehicleClass,
      id: idFor(update.subject),
      subject: update.subject,
      replaces: update.replaces,
      endsProgress: const {'cancelled', 'no_driver'}.contains(update.textKey),
      stageLabels: stage == null
          ? const []
          : [for (final s in DeliveryStage.values) texts.text(s.labelKey)],
      title: update.title ?? texts.text('push_${update.textKey}_title'),
      body: body,
      step: stage?.step,
      steps: stage == null ? 0 : DeliveryStage.values.length,
      stepLabel: stage == null
          ? null
          : texts.text('push_step', [
              '${stage.step}',
              '${DeliveryStage.values.length}',
              texts.text(stage.labelKey),
            ]),
      quiet: quiet,
    );
    await (shownBySystem
        ? target.refresh(notification)
        : target.show(notification));
  }
}
