import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/features/office_shifting/provider/office_shifting_provider.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_scope_screen.dart';
import 'package:movezo/features/office_shifting/widgets/office_flow_widgets.dart';
import 'package:provider/provider.dart';

bool _continueEnabled(WidgetTester tester) => tester
    .widget<OfficePrimaryButton>(find.byType(OfficePrimaryButton))
    .enabled;

void main() {
  test('counters start at 0; inventory needs a count or an Other Item', () {
    final office = OfficeShiftingProvider();
    addTearDown(office.dispose);
    expect(office.inventory.values, everyElement(0));
    expect(office.hasInventory, isFalse);

    office.changeInventory('Server', 1);
    expect(office.hasInventory, isTrue);
    office.changeInventory('Server', -1);
    expect(office.hasInventory, isFalse);

    office.addCustomInventoryItem(
      title: 'Aquarium',
      description: 'Large tank',
      image: XFile('tank.jpg'),
    );
    expect(office.hasInventory, isTrue);
  });

  testWidgets('Scope Continue is disabled until something is counted', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 844));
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

    // Desk, chair, server rack and crate artwork per tile.
    final images = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => (image.image as AssetImage).assetName)
        .toSet();
    expect(
      images,
      containsAll([
        CommonImages.Workstations,
        CommonImages.Seats,
        CommonImages.Server,
        CommonImages.Heavy_Assets,
      ]),
    );

    expect(find.text('0'), findsNWidgets(4));
    expect(_continueEnabled(tester), isFalse);

    await tester.tap(find.byKey(const ValueKey('office-inventory-add-Seats')));
    await tester.pump();
    expect(_continueEnabled(tester), isTrue);

    await tester.tap(
      find.byKey(const ValueKey('office-inventory-minus-Seats')),
    );
    await tester.pump();
    expect(_continueEnabled(tester), isFalse);
    expect(tester.takeException(), isNull);
  });
}
