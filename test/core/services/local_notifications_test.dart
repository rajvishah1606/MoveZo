import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/push/live_activity.dart';
import 'package:movezo/core/services/push/local_notifications.dart';
import 'package:movezo/core/services/push/status_notifier.dart';
import 'package:movezo/core/widgets/delivery_progress_banner.dart';
import 'package:movezo/routes/app_navigator.dart';

/// Records the ordinary notifications that would be posted.
class _Plugin implements FlutterLocalNotificationsPlugin {
  final posted = <String?>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #show) {
      posted.add(invocation.namedArguments[#title] as String?);
      return Future<void>.value();
    }
    if (invocation.memberName == #initialize) return Future<bool?>.value(true);
    if (invocation.memberName == #getNotificationAppLaunchDetails) {
      return Future<NotificationAppLaunchDetails?>.value();
    }
    if (invocation.memberName == #resolvePlatformSpecificImplementation) {
      return null;
    }
    return Future<void>.value();
  }
}

const _onTheWay = PhoneNotification(
  id: 1,
  subject: 'trip-12',
  title: 'On the way',
  body: 'Your shipment is on the way to the drop.',
  step: 4,
  steps: 5,
  stepLabel: 'Step 4 of 5 · On the way',
  stageLabels: ['Booked', 'Assigned', 'Pickup', 'On the way', 'Delivered'],
);

void main() {
  final calls = <MethodCall>[];
  late bool activityShows;
  late bool open;
  late _Plugin plugin;
  late DeliveryProgressBanner banner;
  late LocalNotifications notifications;

  setUp(() {
    calls.clear();
    activityShows = true;
    open = false;
    plugin = _Plugin();
    banner = DeliveryProgressBanner();
    notifications = LocalNotifications(
      plugin: plugin,
      banner: banner,
      appIsOpen: () => open,
    );
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(LiveActivity.channel, (call) async {
          calls.add(call);
          return activityShows;
        });
  });

  void iosTest(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(
        name,
        body,
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      navigatorKey: AppNavigator.navigatorKey,
      home: const Scaffold(),
    ),
  );

  iosTest('in the background the Live Activity alerts', (tester) async {
    await notifications.show(_onTheWay);

    expect(calls.single.method, 'show');
    expect(calls.single.arguments['subject'], 'trip-12');
    expect(calls.single.arguments['step'], 4);
    expect(calls.single.arguments['alert'], isTrue);
    expect(plugin.posted, isEmpty);
  });

  iosTest('without a Live Activity a notification is posted', (tester) async {
    activityShows = false;
    await notifications.show(_onTheWay);

    expect(plugin.posted, ['On the way']);
  });

  iosTest('the open app shows a banner with the progress bar', (tester) async {
    open = true;
    var tapped = false;
    await pumpApp(tester);
    await notifications.start(onTap: () => tapped = true);
    await notifications.show(_onTheWay);
    await tester.pump();

    expect(calls.single.arguments['alert'], isFalse);
    expect(plugin.posted, isEmpty);
    expect(find.text('On the way'), findsOneWidget);
    expect(find.text('Step 4 of 5 · On the way'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.8,
    );

    await tester.tap(find.byKey(const ValueKey('delivery-progress-banner')));
    await tester.pump();
    expect(tapped, isTrue);
    expect(find.text('On the way'), findsNothing);
  });

  iosTest('the banner leaves by itself', (tester) async {
    open = true;
    await pumpApp(tester);
    await notifications.show(_onTheWay);
    await tester.pump();
    await tester.pump(DeliveryProgressBanner.visibleFor);

    expect(find.text('On the way'), findsNothing);
  });

  iosTest('a cancelled delivery ends its activity and notifies', (
    tester,
  ) async {
    await notifications.show(
      const PhoneNotification(
        id: 1,
        subject: 'trip-12',
        title: 'Booking cancelled',
        body: '',
        endsProgress: true,
      ),
    );

    expect(calls.single.method, 'end');
    expect(plugin.posted, ['Booking cancelled']);
  });

  iosTest('a message the phone shows only updates the activity', (
    tester,
  ) async {
    await notifications.refresh(_onTheWay);

    expect(calls.single.arguments['alert'], isFalse);
    expect(plugin.posted, isEmpty);
  });

  testWidgets(
    'Android keeps the progress in its notification',
    (tester) async {
      open = true;
      await notifications.show(_onTheWay);
      await notifications.refresh(_onTheWay);

      expect(calls, isEmpty);
      expect(plugin.posted, ['On the way']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
