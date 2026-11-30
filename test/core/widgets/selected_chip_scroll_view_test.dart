import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/selected_chip_scroll_view.dart';

Widget _chips(int count, int selectedIndex) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 200,
        child: SelectedChipScrollView(
          selectedIndex: selectedIndex,
          itemCount: count,
          itemExtent: 60,
          child: Row(
            children: [
              for (var i = 0; i < count; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                SizedBox(width: 60, height: 40, child: Text('chip $i')),
              ],
            ],
          ),
        ),
      ),
    ),
  ),
);

bool _fullyVisible(WidgetTester tester, String label) {
  final viewport = tester.getRect(find.byType(SingleChildScrollView));
  final chip = tester.getRect(find.text(label));
  return chip.left >= viewport.left - 0.5 && chip.right <= viewport.right + 0.5;
}

void main() {
  testWidgets('scrolls to a custom chip appended and selected at the end', (
    tester,
  ) async {
    await tester.pumpWidget(_chips(5, 1));
    await tester.pumpAndSettle();
    expect(_fullyVisible(tester, 'chip 1'), isTrue);

    // Picking a custom date/time appends a sixth chip and selects it.
    await tester.pumpWidget(_chips(6, 5));
    await tester.pumpAndSettle();
    expect(_fullyVisible(tester, 'chip 5'), isTrue);
    expect(_fullyVisible(tester, 'chip 0'), isFalse);

    // Choosing a quick chip again scrolls back to it.
    await tester.pumpWidget(_chips(6, 0));
    await tester.pumpAndSettle();
    expect(_fullyVisible(tester, 'chip 0'), isTrue);
  });

  testWidgets('shows an existing off-screen selection on first build', (
    tester,
  ) async {
    await tester.pumpWidget(_chips(6, 5));
    await tester.pumpAndSettle();
    expect(_fullyVisible(tester, 'chip 5'), isTrue);
  });
}
