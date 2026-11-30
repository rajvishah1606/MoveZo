import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/notifications/model/app_notification.dart';
import 'package:movezo/features/notifications/provider/notifications_provider.dart';
import 'package:movezo/features/notifications/screens/notifications_screen.dart';
import 'package:movezo/features/notifications/services/notification_preferences_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends ApiService {
  _FakeApi(this.pages);

  /// Page number → response.
  final Map<int, dynamic> pages;
  final List<String> getUrls = [];
  final List<Map<String, dynamic>> postBodies = [];
  final List<String> postUrls = [];
  Object? getError;
  Object? postError;
  dynamic patchResponse;
  Map<String, dynamic>? patchBody;
  String? patchUrl;

  @override
  Future<dynamic> patch(
    String url,
    Map<String, dynamic> body, {
    bool requiresAuth = false,
  }) async {
    patchUrl = url;
    patchBody = body;
    return patchResponse;
  }

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    getUrls.add(url);
    if (getError != null) throw getError!;
    final page = int.parse(Uri.parse(url).queryParameters['page']!);
    return pages[page] ?? {'data': []};
  }

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    postUrls.add(url);
    postBodies.add(body);
    if (postError != null) throw postError!;
    return {'status': true};
  }
}

final _today = DateTime.now().toUtc().toIso8601String();

Map<String, dynamic> _shipment = {
  'id': 'n1',
  'type': 'shipment_update',
  'title': 'MVZEE-238921',
  'body': 'Your home shifting (MVZ-78420) has been picked up.',
  'createdAt': _today,
  'isRead': false,
  'data': {
    'steps': ['Submitted', 'In Review', 'Resolution', 'Cancel'],
    'currentStep': 1,
  },
};

Map<String, dynamic> _wallet = {
  'id': 'n2',
  'type': 'WALLET_CREDIT',
  'title': '₹500 added to your wallet',
  'message': 'Cashback from your last booking has been credited.',
  'createdAt': _today,
  'readAt': '2026-11-15T10:00:00Z',
};

Map<String, dynamic> _promo = {
  'id': 'n3',
  'category': 'promotion',
  'title': 'Flat 15% Off on Home Shifting!',
  'body': 'Book your home move this week and get 15% off. Use code: MOVE15',
  'createdAt': _today,
};

Map<String, dynamic> _app = {
  'id': 'n4',
  'type': 'app_update',
  'title': 'A new version is available!',
  'body': 'Update to Movezo v3.4.0.',
  'createdAt': _today,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  group('AppNotification.fromJson', () {
    test('maps types to tabs and reads aliases', () {
      final shipment = AppNotification.fromJson(_shipment);
      expect(shipment.category, NotificationCategory.shipment);
      expect(shipment.isRead, isFalse);
      expect(shipment.steps.map((s) => s.label), [
        'Submitted',
        'In Review',
        'Resolution',
        'Cancel',
      ]);
      expect(shipment.steps.map((s) => s.done), [true, true, false, false]);

      final wallet = AppNotification.fromJson(_wallet);
      expect(wallet.category, NotificationCategory.wallet);
      expect(wallet.body, startsWith('Cashback'));
      expect(wallet.isRead, isTrue);
      expect(wallet.steps, isEmpty);

      final promo = AppNotification.fromJson(_promo);
      expect(promo.category, NotificationCategory.promotion);
      expect(promo.promoCode, 'MOVE15');

      expect(
        AppNotification.fromJson(_app).category,
        NotificationCategory.update,
      );
    });

    test('step maps with done flags', () {
      final n = AppNotification.fromJson({
        'id': 'x',
        'type': 'dispute',
        'title': 't',
        'data': {
          'steps': [
            {'label': 'Submitted', 'done': true},
            {'title': 'In Review', 'completed': false},
          ],
        },
      });
      expect(n.steps.map((s) => s.done), [true, false]);
      expect(n.steps.last.label, 'In Review');
    });
  });

  group('documented API response', () {
    const documented = {
      'status': true,
      'statusCode': 200,
      'data': {
        'notifications': [
          {
            'id': '7f9ddacc-4c6e-4553-b5ea-0b0c5ab71ca8',
            'type': 'promotion',
            'title': 'Flat 20% off',
            'message': 'Book your next delivery and get 20% off.',
            'data': {
              'promoCode': 'MOVE20',
              'campaignId': '7f9ddacc-4c6e-4553-b5ea-0b0c5ab71ca8',
            },
            'triggeredChannels': ['in_app'],
            'isRead': false,
            'readAt': null,
            'createdAt': '2026-11-16T10:00:00.000Z',
          },
        ],
      },
      'meta': {'total': 1, 'unread': 1, 'page': 1, 'limit': 20, 'pageCount': 1},
    };

    test('parses the documented list response', () async {
      final provider = NotificationsProvider(
        apiService: _FakeApi({1: documented}),
      );
      addTearDown(provider.dispose);

      await provider.load();

      final n = provider.notifications.single;
      expect(n.id, '7f9ddacc-4c6e-4553-b5ea-0b0c5ab71ca8');
      expect(n.category, NotificationCategory.promotion);
      expect(n.title, 'Flat 20% off');
      expect(n.body, 'Book your next delivery and get 20% off.');
      expect(n.promoCode, 'MOVE20');
      expect(n.isRead, isFalse);
      expect(n.createdAt, DateTime.utc(2026, 11, 16, 10).toLocal());
      expect(provider.unreadCount, 1);
      expect(provider.hasMore, isFalse);
    });

    test('meta.pageCount decides paging and meta.unread the count', () async {
      final api = _FakeApi({
        1: {
          'data': {
            'notifications': [_shipment],
          },
          'meta': {'unread': 7, 'page': 1, 'pageCount': 2},
        },
        2: {
          'data': {
            'notifications': [_wallet],
          },
          'meta': {'unread': 7, 'page': 2, 'pageCount': 2},
        },
      });
      final provider = NotificationsProvider(apiService: api);
      addTearDown(provider.dispose);

      await provider.load();
      expect(provider.hasMore, isTrue);
      expect(provider.unreadCount, 7);

      await provider.markRead(provider.notifications.first);
      expect(provider.unreadCount, 6);

      await provider.loadMore();
      expect(provider.notifications, hasLength(2));
      expect(provider.hasMore, isFalse);
    });

    test('markAllRead posts all: true and clears every unread row', () async {
      final api = _FakeApi({
        1: {
          'data': {
            'notifications': [_shipment, _promo],
          },
          'meta': {'unread': 5, 'pageCount': 1},
        },
      });
      final provider = NotificationsProvider(apiService: api);
      addTearDown(provider.dispose);
      await provider.load();

      expect(await provider.markAllRead(), isTrue);

      expect(api.postBodies.single, {'all': true});
      expect(provider.notifications.every((n) => n.isRead), isTrue);
      expect(provider.unreadCount, 0);
    });

    test('markAllRead failure keeps rows unread', () async {
      final api = _FakeApi({
        1: {
          'data': {
            'notifications': [_shipment],
          },
        },
      })..postError = Exception('offline');
      final provider = NotificationsProvider(apiService: api);
      addTearDown(provider.dispose);
      await provider.load();

      expect(await provider.markAllRead(), isFalse);
      expect(provider.notifications.single.isRead, isFalse);
      expect(provider.isMarkingAll, isFalse);
    });

    test('pushFrom reads channels.fcm from auth/me preferences', () {
      expect(
        NotificationPreferencesApi.pushFrom({
          'channels': {'inApp': true, 'fcm': false},
        }),
        isFalse,
      );
      expect(NotificationPreferencesApi.pushFrom(null), isNull);
      expect(NotificationPreferencesApi.pushFrom({'channels': {}}), isNull);
    });

    test('push preference sends only channels.fcm and stores it', () async {
      final api = _FakeApi({})
        ..patchResponse = {
          'status': true,
          'data': {
            'preferences': {
              'channels': {'inApp': true, 'fcm': false},
              'types': {'promotions': true},
            },
          },
        };

      final confirmed = await NotificationPreferencesApi(
        apiService: api,
      ).setPushEnabled(false);

      expect(api.patchUrl, ApiEndpoints.notificationPreferences);
      expect(api.patchBody, {
        'channels': {'fcm': false},
      });
      expect(confirmed, isFalse);
      expect(await NotificationPreferencesApi.pushEnabled(), isFalse);
    });
  });

  group('NotificationsProvider', () {
    test('loads page 1 with auth query and filters by tab', () async {
      final api = _FakeApi({
        1: {
          'data': {
            'items': [_shipment, _wallet, _promo, _app],
          },
        },
      });
      final provider = NotificationsProvider(apiService: api);
      addTearDown(provider.dispose);

      await provider.load();

      final url = Uri.parse(api.getUrls.single);
      expect(url.path, Uri.parse(ApiEndpoints.notifications).path);
      expect(url.queryParameters, {'page': '1', 'limit': '20'});
      expect(provider.notifications, hasLength(4));
      expect(provider.unreadCount, 3);
      expect(provider.hasMore, isFalse);

      provider.setFilter(NotificationCategory.wallet);
      expect(provider.notifications.map((n) => n.id), ['n2']);
      provider.setFilter(null);
      expect(provider.notifications, hasLength(4));
    });

    test('loadMore appends the next page when page 1 was full', () async {
      final full = List.generate(
        NotificationsProvider.pageSize,
        (i) => {..._app, 'id': 'p$i'},
      );
      final api = _FakeApi({
        1: {'data': full},
        2: {
          'data': [_wallet],
        },
      });
      final provider = NotificationsProvider(apiService: api);
      addTearDown(provider.dispose);

      await provider.load();
      expect(provider.hasMore, isTrue);
      await provider.loadMore();

      expect(provider.notifications, hasLength(21));
      expect(provider.hasMore, isFalse);
      expect(Uri.parse(api.getUrls.last).queryParameters['page'], '2');
    });

    test('markRead updates locally and posts the id', () async {
      final api = _FakeApi({
        1: {
          'data': [_shipment],
        },
      });
      final provider = NotificationsProvider(apiService: api);
      addTearDown(provider.dispose);
      await provider.load();

      await provider.markRead(provider.notifications.single);

      expect(provider.notifications.single.isRead, isTrue);
      expect(api.postUrls.single, ApiEndpoints.markNotificationsRead);
      expect(api.postBodies.single, {
        'notificationIds': ['n1'],
      });

      // Already read: no second call.
      await provider.markRead(provider.notifications.single);
      expect(api.postUrls, hasLength(1));
    });

    test('load failure exposes a message', () async {
      final api = _FakeApi({})
        ..getError = ApiException(statusCode: 500, message: 'Server down');
      final provider = NotificationsProvider(apiService: api);
      addTearDown(provider.dispose);

      await provider.load();

      expect(provider.errorMessage, 'Server down');
      expect(provider.isLoading, isFalse);
    });
  });

  group('NotificationsScreen', () {
    Future<_FakeApi> pump(WidgetTester tester, Map<int, dynamic> pages) async {
      final api = _FakeApi(pages);
      final provider = NotificationsProvider(apiService: api);
      addTearDown(provider.dispose);
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          fallbackLocale: const Locale('en'),
          child: MaterialApp(home: NotificationsScreen(provider: provider)),
        ),
      );
      await tester.pumpAndSettle();
      return api;
    }

    testWidgets('shows tabs, rows, progress, unread dots and filters', (
      tester,
    ) async {
      await pump(tester, {
        1: {
          'data': [_shipment, _wallet, _promo],
        },
      });

      expect(find.text('my_notifications'.tr()), findsOneWidget);
      for (final tab in ['all', 'shipment', 'wallet', 'promotion', 'update']) {
        expect(find.text('notification_tab_$tab'.tr()), findsOneWidget);
      }
      expect(find.text('MVZEE-238921'), findsOneWidget);
      expect(find.text('notification_label_shipment'.tr()), findsOneWidget);
      expect(find.text('In Review'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsNWidgets(2));
      // Shipment and promotion are unread; wallet is read.
      expect(
        find.byKey(const ValueKey('notification-unread-dot')),
        findsNWidgets(2),
      );

      await tester.tap(find.byKey(const ValueKey('notification-tab-wallet')));
      await tester.pumpAndSettle();
      expect(find.text('₹500 added to your wallet'), findsOneWidget);
      expect(find.text('MVZEE-238921'), findsNothing);
    });

    testWidgets('tapping an unread row marks it read', (tester) async {
      final api = await pump(tester, {
        1: {
          'data': [_shipment],
        },
      });

      await tester.tap(find.text('MVZEE-238921'));
      await tester.pumpAndSettle();

      expect(api.postBodies.single, {
        'notificationIds': ['n1'],
      });
      expect(
        find.byKey(const ValueKey('notification-unread-dot')),
        findsNothing,
      );
    });

    testWidgets('empty list shows the empty message', (tester) async {
      await pump(tester, {
        1: {'data': []},
      });
      expect(find.text('notifications_empty'.tr()), findsOneWidget);
    });
  });
}
