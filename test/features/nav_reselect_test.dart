import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_floating_navigation_bar.dart';
import 'package:nutrivision_capstone_project/main.dart';

// Owner request, 2026-12-03: tapping the tab you are on returns to the top of
// the page (it did nothing). Plan: agents/tests/features/shared-ui.md.
void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  /// The furthest scrolled vertical scroll position on the page.
  double scrolled(WidgetTester tester) {
    var most = 0.0;
    for (final state in tester.stateList<ScrollableState>(
      find.byType(Scrollable),
    )) {
      final position = state.position;
      if (position.axis == Axis.vertical && position.pixels > most) {
        most = position.pixels;
      }
    }
    return most;
  }

  for (final (route, tab) in const [
    ('/home', 'Home'),
    ('/meal-plan', 'Meal Plan'),
    ('/discover', 'Discover'),
    ('/progress', 'Progress'),
    ('/profile', 'Profile'),
  ]) {
    testWidgets('tapping $tab while on it scrolls back to the top', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      AppRouter.router.go(route);
      await tester.pumpWidget(const NutriVisionApp());
      await settle(tester);

      await tester.dragFrom(const Offset(160, 400), const Offset(0, -220));
      await settle(tester);
      expect(scrolled(tester), greaterThan(40), reason: 'scrolled first');

      await tester.tap(
        find.descendant(
          of: find.byType(AppFloatingNavigationBar),
          matching: find.text(tab),
        ),
      );
      await settle(tester);

      expect(scrolled(tester), lessThan(1));
    });
  }
}
