// TEMPORARY design-comparison harness. Delete after the design audit.
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/app_text_scale_lock.dart';
import 'package:movezo/features/address/provider/address_provider.dart';
import 'package:movezo/features/address/provider/recent_address_provider.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/office_shifting/provider/office_shifting_provider.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_bids_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_company_details_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_operations_screens.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_scope_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_sites_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_survey_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_site_details_screen.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/main.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'render_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await loadAppFonts();
  });

  Future<void> render(
    WidgetTester tester,
    String name,
    double height,
    Widget screen, {
    void Function(OfficeShiftingProvider)? setup,
  }) async {
    await setView(tester, height);
    final office = OfficeShiftingProvider();
    await tester.pumpWidget(
      renderWrap(
        EasyLocalization(
          supportedLocales: const [Locale('en')],
          path: 'assets/translations',
          fallbackLocale: const Locale('en'),
          startLocale: const Locale('en'),
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: office),
              ChangeNotifierProvider(create: (_) => FindingDriverProvider()),
              ChangeNotifierProvider(create: (_) => OrdersProvider()),
              ChangeNotifierProvider(create: (_) => AddressProvider()),
              ChangeNotifierProvider(create: (_) => RecentAddressProvider()),
            ],
            child: Builder(
              builder: (context) => MaterialApp(
                debugShowCheckedModeBanner: false,
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: context.localizationDelegates,
                theme: buildMovezoTheme(),
                builder: (context, child) => AppTextScaleLock(child: child!),
                home: screen,
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 2; i++) {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
    office.companyNameController.text = 'Movezo pvt ltd';
    office.gstinController.text = '24ABCDE1234F1Z5';
    office.contactNameController.text = 'Jimmy';
    office.contactNumberController.text = '8866937834';
    office.roleController.text = 'Manager of Sales Department';
    office.fromController.text = 'Swastik Char Rasta';
    office.toController.text = 'Airport Road';
    office.siteContactController.text = 'Jayesh Chandnani';
    office.sitePhoneController.text = '8866937834';
    setup?.call(office);
    office.notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await snap(tester, name);
  }

  testWidgets('01 company', (t) async {
    await render(
      t,
      '01_company',
      1087,
      const OfficeShiftingCompanyDetailsScreen(),
    );
  });
  testWidgets('02 scope', (t) async {
    await render(t, '02_scope', 844, const OfficeShiftingScopeScreen());
  });
  testWidgets('05 sites', (t) async {
    await render(t, '05_sites', 970, const OfficeShiftingSitesScreen());
  });
  testWidgets('06 pickup', (t) async {
    await render(
      t,
      '06_pickup',
      1112,
      const OfficeSiteDetailsScreen(
        isPickup: true,
        initialSelection: OfficeSiteSelection(
          address: 'Swastik Char Rasta',
          latitude: 23.03,
          longitude: 72.56,
        ),
      ),
    );
  });
  testWidgets('07 drop', (t) async {
    await render(
      t,
      '07_drop',
      1327,
      const OfficeSiteDetailsScreen(
        isPickup: false,
        initialSelection: OfficeSiteSelection(
          address: 'Airport Road',
          latitude: 23.07,
          longitude: 72.62,
        ),
      ),
    );
  });
  testWidgets('08 survey', (t) async {
    await render(t, '08_survey', 844, const OfficeShiftingSurveyScreen());
  });
  testWidgets('11 bids', (t) async {
    await render(t, '11_bids', 903, const OfficeShiftingBidsScreen());
  });
  testWidgets('13 approvals', (t) async {
    await render(t, '13_approvals', 844, const OfficeApprovalGateScreen());
  });
  testWidgets('15 contract', (t) async {
    await render(t, '15_contract', 1306, const OfficeContractPaymentScreen());
  });
}
