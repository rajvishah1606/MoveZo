import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/features/home_shifting/model/home_shifting_models.dart';
import 'package:movezo/features/home_shifting/provider/home_shifting_provider.dart';
import 'package:movezo/features/home_shifting/screens/home_shifting_flow_screens.dart';
import 'package:provider/provider.dart';

void main() {
  test('only the four defaults show, reusing matching API codes', () {
    final options = HomeShiftingProvider.defaultInventoryOptions(const [
      HomeInventoryOption(code: 'sofa', name: 'Sofa', description: ''),
      HomeInventoryOption(
        code: 'fridge_double',
        name: 'Fridge',
        description: '',
      ),
      HomeInventoryOption(code: 'almirah', name: 'Cupboard', description: ''),
    ]);
    expect(options.map((o) => o.name), ['Bed', 'Cupboard', 'Table', 'Fridge']);
    expect(options.map((o) => o.code), [
      'bed',
      'almirah',
      'table',
      'fridge_double',
    ]);
  });

  testWidgets('inventory tiles show each item with its own image', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final provider = HomeShiftingProvider()
      ..inventoryOptions = HomeShiftingProvider.defaultInventoryOptions(
        const [],
      );
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: HomeShiftingInventoryScreen()),
      ),
    );
    await tester.pump();

    for (final (name, image) in [
      ('Bed', CommonImages.Bed),
      ('Cupboard', CommonImages.Cupboard),
      ('Table', CommonImages.table),
      ('Fridge', CommonImages.Fridge),
    ]) {
      expect(find.text(name), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName == image,
        ),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
  });
}
