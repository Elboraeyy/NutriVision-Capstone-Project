import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/main.dart';

// Owner request, 2026-12-03: on Progress and Nutrition insights the green
// header stays at the top while scrolling, and the nutrition card shrinks to
// a compact summary pinned under it. Plan: agents/tests/features/progress.md.
void main() {
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 2; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
    }
  }

  Future<void> open(WidgetTester tester, String route, Size size) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AppRouter.router.go(route);
    await tester.pumpWidget(const NutriVisionApp());
    await settle(tester);
  }

  Finder pinned() => find.bySemanticsLabel(RegExp(r'^Pinned summary: '));

  double offset(WidgetTester tester) => tester
      .stateList<ScrollableState>(find.byType(Scrollable))
      .map((s) => s.position)
      .where((p) => p.axis == Axis.vertical)
      .fold<double>(0, (most, p) => p.pixels > most ? p.pixels : most);

  for (final (route, title) in const [
    ('/progress', 'Progress'),
    ('/progress/insights', 'Nutrition insights'),
  ]) {
    testWidgets('$title pins its header and a compact summary', (tester) async {
      await open(tester, route, const Size(390, 844));
      expect(pinned(), findsNothing);

      await tester.dragFrom(const Offset(195, 600), const Offset(0, -400));
      await settle(tester);

      expect(pinned(), findsOneWidget);
      // The pinned title (Progress is also the tab's label).
      expect(find.text(title), findsWidgets);

      // Owner report, 2026-12-04: the page showed through around the pinned
      // card. A cream backdrop covers everything from the top of the screen
      // to below the card, so only the card shows there.
      final backdrop = find.byKey(const ValueKey('pinned-backdrop'));
      expect(backdrop, findsOneWidget);
      final backdropRect = tester.getRect(backdrop);
      final cardRect = tester.getRect(pinned());
      expect(backdropRect.top, 0);
      expect(backdropRect.left, 0);
      expect(backdropRect.right, 390);
      expect(backdropRect.bottom, greaterThan(cardRect.bottom));
      // Solid cream at the top, fading out under the card instead of
      // cutting the page off (owner report, 2026-12-04).
      final gradient =
          (tester.widget<Container>(backdrop).decoration! as BoxDecoration)
                  .gradient!
              as LinearGradient;
      expect(gradient.colors.first, const Color(0xFFF7F4EC));
      expect(gradient.colors.last.a, 0);

      // Tapping the summary goes back to the top, where the full card is.
      await tester.tap(pinned());
      await settle(tester);
      expect(offset(tester), lessThan(1));
      expect(pinned(), findsNothing);
    });

    for (final size in const [Size(320, 568), Size(430, 932)]) {
      testWidgets('$title pinned summary fits at ${size.width.toInt()} wide', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(tester, route, size);
        await tester.dragFrom(
          Offset(size.width / 2, size.height * .7),
          const Offset(0, -400),
        );
        await settle(tester);

        expect(pinned(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
