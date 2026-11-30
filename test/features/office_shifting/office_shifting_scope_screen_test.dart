import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/common_font.dart';
import 'package:movezo/features/office_shifting/provider/office_shifting_provider.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_scope_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_sites_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_survey_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_bids_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_operations_screens.dart';
import 'package:movezo/features/office_shifting/screens/office_site_details_screen.dart';
import 'package:movezo/features/office_shifting/widgets/office_flow_widgets.dart';
import 'package:provider/provider.dart';
import 'package:movezo/services/screens/place_search_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('scope screen keeps navigation controls visible at Figma size', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => OfficeShiftingProvider(),
        child: const MaterialApp(home: OfficeShiftingScopeScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(OfficeBackButton), findsOneWidget);
    expect(find.byType(OfficePrimaryButton), findsOneWidget);
    expect(tester.getTopLeft(find.byType(OfficeBackButton)).dy, lessThan(130));
    expect(tester.getBottomRight(find.byType(OfficePrimaryButton)).dy, 844);
    expect(tester.takeException(), isNull);

    final gradientInk = tester.widgetList<Ink>(find.byType(Ink)).any((ink) {
      final decoration = ink.decoration;
      return decoration is BoxDecoration && decoration.gradient != null;
    });
    expect(gradientInk, isTrue);
    expect(find.text('Conference table'), findsNothing);
    expect(find.text('Storage cabinet'), findsNothing);
    expect(find.text('Other Item'), findsNothing);
  });

  testWidgets('sites location field opens the existing Places search flow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => OfficeShiftingProvider(),
        child: const MaterialApp(home: OfficeShiftingSitesScreen()),
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(OfficeInputField).first);
    await tester.pumpAndSettle();

    expect(find.byType(PlaceSearchScreen), findsOneWidget);
  });

  for (final screen in <(String, Widget)>[
    ('sites', const OfficeShiftingSitesScreen()),
    ('survey', const OfficeShiftingSurveyScreen()),
    ('bids', const OfficeShiftingBidsScreen()),
    ('approval gate', const OfficeApprovalGateScreen()),
    ('contract payment', const OfficeContractPaymentScreen()),
    ('finding driver', const OfficeFindingDriverScreen()),
    ('live tracking', const OfficeLiveTrackingScreen()),
    ('epod invoice', const OfficeEpodInvoiceScreen()),
    ('rate trip', const OfficeRateTripScreen()),
    ('support dispute', const OfficeDisputeScreen()),
  ]) {
    testWidgets('${screen.$1} screen has no 402×844 layout overflow', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(402, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => OfficeShiftingProvider(),
          child: MaterialApp(home: screen.$2),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('dispute reasons keep the common font sizes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: OfficeDisputeScreen()));
    await tester.pump();

    for (final (label, size) in <(String, double)>[
      ('Damage to Goods', Fonts.sizeBold), // selected by default
      ('Short Pickup / Delivery', Fonts.sizeRegular),
      ('Communication', Fonts.sizeRegular),
    ]) {
      expect(tester.widget<Text>(find.text(label)).style!.fontSize, size);
      expect(
        find.ancestor(of: find.text(label), matching: find.byType(FittedBox)),
        findsNothing,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bids tabs reorder movers and Accept Bid opens Approval Gate', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(home: OfficeShiftingBidsScreen()),
    );
    await tester.pump();

    await tester.tap(find.text('FASTEST').first);
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('Shree Logistics')).dy,
      lessThan(tester.getTopLeft(find.text('Raj Patel')).dy),
    );

    await tester.tap(find.text('office_accept_bid').first);
    await tester.pumpAndSettle();
    expect(find.byType(OfficeApprovalGateScreen), findsOneWidget);
  });

  testWidgets('office site details exposes office fields before submit', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: OfficeSiteDetailsScreen(
          initialSelection: OfficeSiteSelection(
            address: 'Swastik Char Rasta',
            latitude: 23.03,
            longitude: 72.56,
          ),
          isPickup: true,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Office/Unit no.'), findsOneWidget);
    expect(find.text('Building/Tower'), findsOneWidget);
    expect(find.text('How Many Floors'), findsOneWidget);
    expect(find.text('Submit'), findsOneWidget);
  });
}
