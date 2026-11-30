import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/home/screens/coming_soon_screen.dart';
import 'package:movezo/features/home/widgets/services_grid_matrix.dart';

void main() {
  testWidgets('service boxes fill the width responsively at fixed height', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.symmetric(horizontal: 25),
            child: ServicesGridMatrix(),
          ),
        ),
      ),
    );

    for (var index = 0; index < 5; index++) {
      expect(
        tester.getSize(find.byKey(ValueKey('service-tile-$index'))).height,
        ServicesGridMatrix.tileHeight,
      );
    }
    final first = tester.getRect(find.byKey(const ValueKey('service-tile-0')));
    final second = tester.getRect(find.byKey(const ValueKey('service-tile-1')));
    final third = tester.getRect(find.byKey(const ValueKey('service-tile-2')));
    expect(first.width, second.width);
    expect(second.width, third.width);
    expect(first.left, closeTo(25, 0.001));
    expect(third.right, closeTo(377, 0.001));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Soon tiles do nothing when tapped', (tester) async {
    final toasts = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ServicesGridMatrix(showToast: toasts.add)),
      ),
    );

    for (var index = 0; index < 5; index++) {
      final inkWell = tester.widget<InkWell>(
        find.descendant(
          of: find.byKey(ValueKey('service-tile-$index')),
          matching: find.byType(InkWell),
        ),
      );
      expect(inkWell.onTap, isNull);
      await tester.tap(find.byKey(ValueKey('service-tile-$index')));
      await tester.pumpAndSettle();
      expect(find.byType(ComingSoonScreen), findsNothing);
    }
    expect(toasts, isEmpty);
  });

  testWidgets(
    'every tile shows a #C5C8FF80 Soon pill, top-right, on a light grey card',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ServicesGridMatrix())),
      );

      for (var index = 0; index < 5; index++) {
        final tile = find.byKey(ValueKey('service-tile-$index'));
        final material = tester.widget<Material>(
          find.descendant(of: tile, matching: find.byType(Material)).first,
        );
        // Light grey fill marks the tile as coming soon.
        expect(material.color, const Color(0xFFEEEEEE));
        // Artwork stays in full colour: no fade or colour filter.
        expect(
          find.descendant(of: tile, matching: find.byType(Opacity)),
          findsNothing,
        );
        expect(
          find.descendant(of: tile, matching: find.byType(ColorFiltered)),
          findsNothing,
        );

        // "Soon" pill: #C5C8FF80 background, top-right, clear of the artwork.
        final badge = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(ValueKey('service-soon-$index')),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect(
          (badge.decoration as BoxDecoration).color,
          const Color(0x80C5C8FF),
        );
        final pill = tester.getRect(
          find.byKey(ValueKey('service-soon-$index')),
        );
        final tileRect = tester.getRect(tile);
        final art = tester.getRect(
          find.descendant(of: tile, matching: find.byType(Image)),
        );
        expect(tileRect.right - pill.right, lessThanOrEqualTo(10));
        expect(pill.center.dx, greaterThan(tileRect.center.dx));
        expect(pill.top - tileRect.top, lessThanOrEqualTo(8));
        expect(pill.overlaps(art), isFalse);
      }
      expect(tester.takeException(), isNull);
    },
  );
}
