// TEMPORARY design-comparison harness. Delete after the design audit.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const renderOut =
    '/private/tmp/claude-501/-Users-rajvishah-Documents-Projects-MoveZo/3d3a07ab-8f3b-4940-9e8a-f21683c0a223/scratchpad/render';

Future<void> loadAppFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest) {
    final loader = FontLoader(family['family'] as String);
    for (final f in family['fonts'] as List) {
      loader.addFont(rootBundle.load(f['asset'] as String));
    }
    await loader.load();
  }
}

final renderKey = GlobalKey();

Widget renderWrap(Widget child) =>
    RepaintBoundary(key: renderKey, child: child);

Future<void> setView(WidgetTester tester, double height) async {
  tester.view.physicalSize = Size(402 * 2, height * 2);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform_views,
    (call) async => call.method == 'create' ? 0 : null,
  );
  for (var i = 0; i < 4; i++) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      MethodChannel('plugins.flutter.io/google_maps_$i'),
      (call) async => null,
    );
  }
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 124);
  tester.view.viewPadding = const FakeViewPadding(top: 124);
}

Future<void> precacheAll(WidgetTester tester) async {
  await tester.runAsync(() async {
    final ctx = renderKey.currentContext!;
    final futures = <Future>[];
    void visit(Element e) {
      final w = e.widget;
      if (w is Image) futures.add(precacheImage(w.image, ctx));
      e.visitChildren(visit);
    }

    ctx.visitChildElements(visit);
    await Future.wait(futures);
  });
  await tester.pump();
}

Future<void> snap(WidgetTester tester, String name) async {
  await precacheAll(tester);
  await tester.runAsync(() async {
    final boundary =
        renderKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(renderOut).createSync(recursive: true);
    File('$renderOut/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
