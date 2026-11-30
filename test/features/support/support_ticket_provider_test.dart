import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/support/model/support_ticket.dart';
import 'package:movezo/features/support/provider/support_ticket_provider.dart';
import 'package:movezo/features/support/screens/support_ticket_detail_screen.dart';
import 'package:movezo/features/support/screens/support_tickets_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends ApiService {
  final posts = <(String, Map<String, String>, Map<String, List<String>>)>[];
  final gets = <String>[];
  dynamic Function(String url) onGet = (_) => {'data': [], 'meta': {}};

  @override
  Future<dynamic> multipartPost(
    String url, {
    required Map<String, String> fields,
    Map<String, String> files = const {},
    Map<String, List<String>> fileArrays = const {},
    bool requiresAuth = false,
    void Function(int sentBytes, int totalBytes)? onSendProgress,
  }) async {
    posts.add((url, fields, fileArrays));
    return {
      'data': {
        'id': 'c9b2d095',
        'ticketId': 'c9b2d095',
        'category': fields['category'],
        'issueType': fields['issueType'],
        'orderReference': fields['orderReference'],
        'description': fields['description'],
        'attachments': [
          {'index': 0, 'url': '/api/v2/support/tickets/c9b2d095/attachments/0'},
        ],
        'status': 'open',
        'response': null,
        'firstResponseDueAt': '2026-11-21T12:00:00.000Z',
        'createdAt': '2026-11-21T08:00:00.000Z',
      },
      'meta': {'firstResponseSlaHours': 4},
    };
  }

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    gets.add(url);
    return onGet(url);
  }
}

Map<String, dynamic> _ticket(String id, String status) => {
  'id': id,
  'ticketId': id,
  'category': 'bookings_orders',
  'issueType': 'booking_not_confirmed',
  'orderReference': 'ORD-458921',
  'status': status,
  'createdAt': '2026-11-21T08:00:00.000Z',
};

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  test(
    'create posts the documented multipart fields and reads the ticket',
    () async {
      final api = _FakeApi();
      final provider = SupportTicketProvider(apiService: api);

      final ok = await provider.create(
        category: 'bookings_orders',
        issueType: 'booking_not_confirmed',
        orderReference: 'ORD-458921',
        description: '  My booking has not been confirmed. ',
      );

      expect(ok, isTrue);
      final (url, fields, files) = api.posts.single;
      expect(url, ApiEndpoints.supportTickets);
      expect(fields, {
        'category': 'bookings_orders',
        'issueType': 'booking_not_confirmed',
        'orderReference': 'ORD-458921',
        'description': 'My booking has not been confirmed.',
      });
      expect(files, isEmpty);
      final ticket = provider.lastCreated!;
      expect(ticket.id, 'c9b2d095');
      expect(ticket.status, SupportTicketStatus.open);
      expect(ticket.attachmentUrls.single, contains('/attachments/0'));
      expect(provider.firstResponseSlaHours, 4);
    },
  );

  test('booking is optional: no orderReference field without one', () async {
    final api = _FakeApi();
    await SupportTicketProvider(apiService: api).create(
      category: 'other',
      issueType: 'something_else',
      description: 'Help',
    );
    expect(api.posts.single.$2.containsKey('orderReference'), isFalse);
  });

  test('list pages with a status filter; open count uses meta total', () async {
    final api = _FakeApi()
      ..onGet = (url) => {
        'data': [_ticket('a', 'open'), _ticket('b', 'in_progress')],
        'meta': {'page': 1, 'pageCount': 2, 'total': 7},
      };
    final provider = SupportTicketProvider(apiService: api);

    await provider.loadTickets(status: SupportTicketStatus.inProgress);
    expect(api.gets.last, contains('status=in_progress'));
    expect(api.gets.last, contains('page=1&limit=20'));
    expect(provider.tickets.map((t) => t.id), ['a', 'b']);
    expect(provider.hasMore, isTrue);

    api.onGet = (url) => {
      'data': [_ticket('b', 'in_progress'), _ticket('c', 'resolved')],
      'meta': {'page': 2, 'pageCount': 2},
    };
    await provider.loadMore();
    expect(api.gets.last, contains('page=2'));
    expect(provider.tickets.map((t) => t.id), ['a', 'b', 'c']);
    expect(provider.hasMore, isFalse);

    api.onGet = (url) => {
      'data': [_ticket('a', 'open')],
      'meta': {'total': 7},
    };
    await provider.loadOpenCount();
    expect(api.gets.last, contains('status=open'));
    expect(provider.openCount, 7);
  });

  test(
    'detail keeps list fields and reads status, response, history',
    () async {
      final api = _FakeApi()
        ..onGet = (url) => url.endsWith('/tickets/a')
            ? {
                'data': {
                  'ticketId': 'a',
                  'status': 'in_progress',
                  'response': 'We are checking the booking status.',
                  'history': [
                    {
                      'status': 'in_progress',
                      'response': 'We are checking the booking status.',
                      'createdAt': '2026-11-21T09:00:00.000Z',
                    },
                  ],
                },
                'meta': {},
              }
            : {
                'data': [_ticket('a', 'open')],
                'meta': {},
              };
      final provider = SupportTicketProvider(apiService: api);
      await provider.loadTickets();

      final ticket = await provider.fetchTicket('a');

      expect(api.gets.last, ApiEndpoints.supportTicket('a'));
      expect(ticket.status, SupportTicketStatus.inProgress);
      expect(ticket.response, 'We are checking the booking status.');
      expect(ticket.history.single.status, SupportTicketStatus.inProgress);
      // Not in the detail response: kept from the list row.
      expect(ticket.orderReference, 'ORD-458921');
      expect(ticket.issueType, 'booking_not_confirmed');
    },
  );

  test('attachment paths resolve against the API host', () {
    expect(
      ApiEndpoints.supportAttachmentUrl(
        '/api/v2/support/tickets/a/attachments/0',
      ),
      'https://api.movezo.in/api/v2/support/tickets/a/attachments/0',
    );
  });

  Widget app(Widget home) => EasyLocalization(
    supportedLocales: const [Locale('en')],
    path: 'assets/translations',
    fallbackLocale: const Locale('en'),
    child: MaterialApp(home: home),
  );

  testWidgets('My Support Tickets lists tickets and filters by status', (
    tester,
  ) async {
    final api = _FakeApi()
      ..onGet = (url) => {
        'data': url.contains('status=open')
            ? [_ticket('r', 'resolved')]
            : [_ticket('a', 'open'), _ticket('b', 'in_progress')],
        'meta': {'pageCount': 1},
      };
    final provider = SupportTicketProvider(apiService: api);
    await tester.pumpWidget(app(SupportTicketsScreen(provider: provider)));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('support-ticket-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('support-ticket-b')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('support-filter-open')));
    await tester.pumpAndSettle();
    expect(api.gets.last, contains('status=open'));
    expect(find.byKey(const ValueKey('support-ticket-r')), findsOneWidget);
    expect(find.byKey(const ValueKey('support-ticket-a')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ticket detail shows a 404 as unavailable', (tester) async {
    final api = _FakeApi()
      ..onGet = (url) =>
          throw ApiException(statusCode: 404, message: 'Not found');
    await tester.pumpWidget(
      app(
        SupportTicketDetailScreen(
          ticketId: 'gone',
          provider: SupportTicketProvider(apiService: api),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('support-detail-unavailable')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
