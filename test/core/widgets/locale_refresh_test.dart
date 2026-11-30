import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/locale_refresh.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _text(String language, String key) =>
    (jsonDecode(File('assets/translations/$language.json').readAsStringSync())
            as Map<String, dynamic>)[key]
        as String;

/// Like most app screens: `const`, and translating without a context.
class _Label extends StatelessWidget {
  const _Label(this.translationKey);

  final String translationKey;

  @override
  Widget build(BuildContext context) => Text(translationKey.tr());
}

/// A screen left open underneath, with a hidden tab, a lazy list, a layout
/// builder and text the customer typed.
class _FirstScreen extends StatelessWidget {
  const _FirstScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        const TextField(),
        const SizedBox(
          height: 40,
          child: IndexedStack(children: [_Label('home'), _Label('my_orders')]),
        ),
        LayoutBuilder(builder: (_, _) => const _Label('support')),
        Expanded(
          child: ListView.builder(
            itemCount: 1,
            itemBuilder: (_, _) => const _Label('profile'),
          ),
        ),
      ],
    ),
  );
}

void main() {
  testWidgets('changing language updates every open screen and keeps state', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    final navigator = GlobalKey<NavigatorState>();

    Future<void> settleUntil(Finder finder) async {
      for (var i = 0; i < 30 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('hi')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        startLocale: const Locale('en'),
        child: Builder(
          builder: (context) => MaterialApp(
            navigatorKey: navigator,
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            builder: (_, child) => LocaleRefresh(child: child!),
            home: const _FirstScreen(),
          ),
        ),
      ),
    );
    await settleUntil(find.text(_text('en', 'home')));
    await tester.enterText(find.byType(TextField), 'typed by customer');

    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: _Label('logout')),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text(_text('en', 'logout')));
    await tester.runAsync(() => context.setLocale(const Locale('hi')));
    await settleUntil(find.text(_text('hi', 'logout')));

    // The screen on top updates, and it is still on top.
    expect(find.text(_text('hi', 'logout')), findsOneWidget);
    for (final key in ['home', 'my_orders', 'support', 'profile']) {
      expect(
        find.text(_text('hi', key), skipOffstage: false),
        findsOneWidget,
        reason: key,
      );
      expect(
        find.text(_text('en', key), skipOffstage: false),
        findsNothing,
        reason: key,
      );
    }

    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('typed by customer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
