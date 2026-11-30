import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/movezo_text_field.dart';

void main() {
  testWidgets('shared field renders one Flutter form field', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MovezoTextField())),
    );

    expect(find.byType(MovezoTextField), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
  });
}
