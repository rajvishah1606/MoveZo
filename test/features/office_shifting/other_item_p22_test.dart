import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movezo/features/office_shifting/provider/office_shifting_provider.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_scope_screen.dart';
import 'package:provider/provider.dart';

// 1×1 transparent PNG.
final _png = Uint8List.fromList([
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

Future<OfficeShiftingProvider> _pump(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(402, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final office = OfficeShiftingProvider();
  addTearDown(office.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: office,
      child: const MaterialApp(home: OfficeShiftingScopeScreen()),
    ),
  );
  await tester.pump();
  return office;
}

void main() {
  test('P-22 choices travel in the API description', () {
    final item = OfficeCustomInventoryItem(
      title: 'Conference table',
      description: 'Glass top',
      image: XFile('t.jpg'),
      size: OfficeItemSize.large,
      weight: OfficeItemWeight.from25To100,
      needsDismantling: true,
      fragile: true,
    );
    expect(
      item.apiDescription,
      'Large · 25–100 kg · Needs dismantling · Fragile — Glass top',
    );
    expect(
      OfficeCustomInventoryItem(
        title: 'Plant',
        description: '',
        image: XFile('p.jpg'),
      ).apiDescription,
      isEmpty,
    );
  });

  testWidgets("card reads 'Conference table · Large · Needs dismantling'", (
    tester,
  ) async {
    final office = await _pump(tester);
    office.addCustomInventoryItem(
      title: 'Conference table',
      description: '',
      image: XFile.fromData(_png, name: 'table.png'),
      size: OfficeItemSize.large,
      needsDismantling: true,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final summary = tester.widget<Text>(
      find.byKey(const ValueKey('office-other-item-summary')),
    );
    // Untranslated keys in tests: title · size · dismantling.
    expect(
      summary.textSpan!.toPlainText(),
      'Conference table · office_item_size_large · '
      'office_item_needs_dismantling',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('quantity above 1 and fragile are added to the card', (
    tester,
  ) async {
    final office = await _pump(tester);
    office.addCustomInventoryItem(
      title: 'Chairs',
      description: 'Stack on the left',
      image: XFile.fromData(_png, name: 'c.png'),
      size: OfficeItemSize.small,
      fragile: true,
      quantity: 6,
    );
    await tester.pump();
    final summary = tester.widget<Text>(
      find.byKey(const ValueKey('office-other-item-summary')),
    );
    expect(
      summary.textSpan!.toPlainText(),
      'Chairs · office_item_size_small · office_item_fragile · office_item_qty',
    );
    expect(find.text('Stack on the left'), findsOneWidget);
  });

  testWidgets('sheet has the P-22 fields and requires name, size and photo', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('office_add_other'));
    await tester.pumpAndSettle();

    for (final key in [
      'office-item-name',
      'office-item-size-small',
      'office-item-size-medium',
      'office-item-size-large',
      'office-item-weight-under25',
      'office-item-weight-from25To100',
      'office-item-weight-over100',
      'office-item-qty',
      'office-item-dismantling',
      'office-item-fragile',
      'office-item-note',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    expect(find.text('office_item_note_hint'), findsOneWidget);

    await tester.tap(find.text('office_add_item'));
    await tester.pump();
    expect(find.text('office_item_title_required'), findsOneWidget);
    expect(find.text('office_item_size_required'), findsOneWidget);
    expect(find.text('office_item_image_required'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('office-item-size-large')));
    await tester.tap(find.byKey(const ValueKey('office-item-qty-plus')));
    await tester.pump();
    expect(find.text('office_item_size_required'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('office-item-qty'))).data,
      '2',
    );
    expect(tester.takeException(), isNull);
  });
}
