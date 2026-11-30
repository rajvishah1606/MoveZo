import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/support/model/support_ticket.dart';
import 'package:movezo/features/support/widgets/support_ticket_widgets.dart';

Widget _host(SupportTicketStatus status) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      width: 360,
      child: SupportTicketProgress(
        ticket: SupportTicket(
          id: 't1',
          status: status,
          createdAt: DateTime(2026, 11, 24, 9, 41),
        ),
      ),
    ),
  ),
);

int _doneChecks(WidgetTester tester) =>
    find.byIcon(Icons.check).evaluate().length;

void main() {
  testWidgets('open ticket: only Submitted is done', (tester) async {
    await tester.pumpWidget(_host(SupportTicketStatus.open));
    expect(_doneChecks(tester), 1);
  });

  testWidgets('in progress: Submitted and In Review are done', (tester) async {
    await tester.pumpWidget(_host(SupportTicketStatus.inProgress));
    expect(_doneChecks(tester), 2);
  });

  testWidgets('resolved: first three steps are done', (tester) async {
    await tester.pumpWidget(_host(SupportTicketStatus.resolved));
    expect(_doneChecks(tester), 3);
  });
}
