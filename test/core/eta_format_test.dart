import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/utlis/eta_format.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  test('arrival window rounds down to 5 min and spans 10 min', () {
    expect(
      EtaFormat.arrivalWindow(DateTime(2026, 1, 1, 15, 43)),
      '3:40–3:50 PM',
    );
    expect(EtaFormat.arrivalWindow(DateTime(2026, 1, 1, 9, 5)), '9:05–9:15 AM');
  });

  test('arrival window repeats AM/PM when it crosses noon', () {
    expect(
      EtaFormat.arrivalWindow(DateTime(2026, 1, 1, 11, 57)),
      '11:55 AM–12:05 PM',
    );
  });

  test('approxText marks server ETAs as estimates once', () {
    expect(EtaFormat.approxText('02:15 PM'), '~02:15 PM');
    expect(EtaFormat.approxText('~02:15 PM'), '~02:15 PM');
    expect(EtaFormat.approxText('--'), '--');
    expect(EtaFormat.approxText(null), '');
  });
}
