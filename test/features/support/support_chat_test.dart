import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/support/model/support_ticket.dart';
import 'package:movezo/features/support/screens/support_chat_screen.dart';

void main() {
  test('chat thread is the description then support replies in order', () {
    final ticket = SupportTicket(
      id: 't1',
      status: SupportTicketStatus.inProgress,
      description: 'My shipment is delayed',
      createdAt: DateTime(2026, 11, 24, 8, 15),
      history: [
        SupportTicketEvent(
          status: SupportTicketStatus.open,
          createdAt: DateTime(2026, 11, 24, 8, 15),
        ),
        SupportTicketEvent(
          status: SupportTicketStatus.underReview,
          response: 'We are checking your booking.',
          createdAt: DateTime(2026, 11, 24, 8, 16),
        ),
      ],
      response: 'We are checking your booking.',
    );
    final messages = SupportChatMessage.fromTicket(ticket);
    expect(messages.map((m) => m.fromCustomer), [true, false]);
    expect(messages.first.text, 'My shipment is delayed');
    // The latest response is not repeated when history already holds it.
    expect(messages.length, 2);
  });

  test('falls back to the latest response when history has no remarks', () {
    final messages = SupportChatMessage.fromTicket(
      const SupportTicket(
        id: 't2',
        status: SupportTicketStatus.resolved,
        response: 'Fixed.',
      ),
    );
    expect(messages.single.fromCustomer, isFalse);
    expect(messages.single.text, 'Fixed.');
  });

  testWidgets('reply field is a real text field pinned to the bottom', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        home: SupportChatScreen(
          ticket: SupportTicket(
            id: 't3',
            status: SupportTicketStatus.open,
            description: 'Hello',
          ),
        ),
      ),
    );
    final input = find.byKey(const ValueKey('support-chat-input'));
    await tester.enterText(input, 'Any update?');
    expect(find.text('Any update?'), findsOneWidget);
    // The reply bar is the lowest element on screen.
    final inputBottom = tester.getBottomLeft(input).dy;
    final messagesBottom = tester
        .getBottomLeft(find.byKey(const ValueKey('support-chat-messages')))
        .dy;
    expect(inputBottom, greaterThan(messagesBottom));
    expect(inputBottom, greaterThan(1600 / 2 - 120));
    expect(tester.takeException(), isNull);
  });
}
