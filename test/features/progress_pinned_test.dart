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
    ('/progress', 'Your progress.'),
    ('/progress/insights', 'Nutrition insights.'),
  ]) {
    // Owner request, 2026-12-04 (same as Home): the green header stays still,
    // the nutrition card rises with the page and, at the top of the screen,
    // shrinks with an animation into the compact summary.
    testWidgets('$title keeps its header still and shrinks the card at the '
        'top', (tester) async {
      await open(tester, route, const Size(390, 844));
      expect(pinned(), findsNothing);
      final headerTop = tester.getRect(find.text(title)).top;

      await tester.dragFrom(const Offset(195, 600), const Offset(0, -60));
      await settle(tester);
      expect(offset(tester), greaterThan(20));
      expect(tester.getRect(find.text(title)).top, headerTop);
      expect(pinned(), findsNothing);

      await tester.dragFrom(const Offset(195, 600), const Offset(0, -400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final card = find.byKey(const ValueKey('pinned-card'));
      final mid = tester.getRect(card).height;
      expect(mid, greaterThan(66));

      await settle(tester);
      expect(pinned(), findsOneWidget);
      expect(tester.getRect(card).height, closeTo(66, .5));
      expect(tester.getRect(card).height, lessThan(mid));
      expect(tester.getRect(card).top, closeTo(8, .5));
      // The header did not move.
      expect(tester.getRect(find.text(title)).top, headerTop);

      // Tapping the summary goes back to the top, where the full card is.
      await tester.tap(pinned());
      await settle(tester);
      expect(offset(tester), lessThan(1));
      expect(pinned(), findsNothing);
      expect(card, findsNothing);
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
