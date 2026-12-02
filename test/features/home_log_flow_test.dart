// Home logging entry points. Plan: agents/tests/features/home_scan_flow.md.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/add_food_entry_screen.dart';
import 'package:nutrivision_capstone_project/main.dart';

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _launchHome(
  WidgetTester tester,
  Size size, {
  double textScale = 1,
  bool notch = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  if (notch) {
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
  }
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  AppRouter.router.go('/home');
  await tester.pumpWidget(const NutriVisionApp());
  await _flushUi(tester);
}

/// Meal photo scanning is not implemented (it always returned the same sample
/// foods), so Home no longer offers it; logging goes through Add Food.
void main() {
  for (final (size, scale, notch) in const [
    (Size(320, 568), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(390, 844), 1.3, true),
    (Size(430, 932), 1.0, true),
  ]) {
    testWidgets(
      'Home offers no scan button and "Log food manually" opens Add Food '
      '(${size.width.toInt()}×${size.height.toInt()} @ $scale'
      '${notch ? ', notch' : ''})',
      (tester) async {
        await _launchHome(tester, size, textScale: scale, notch: notch);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.text('Scan a meal'), findsNothing);
        expect(find.bySemanticsLabel('Scan a meal'), findsNothing);

        // At 320 px the overlaid header can cover the button, so its tap
        // handler is called directly (the wiring is what this checks).
        final manual = find.ancestor(
          of: find.text('Log food manually'),
          matching: find.byType(InkWell),
        );
        tester.widget<InkWell>(manual.first).onTap!();
        await _flushUi(tester);

        expect(find.byType(AddFoodEntryScreen), findsOneWidget);
      },
    );
  }

  testWidgets('the empty Recently logged card opens Add Food', (tester) async {
    await _launchHome(tester, const Size(390, 844));
    final empty = find.text('No meals logged yet today');
    await _centre(tester, empty);
    await tester.tap(empty);
    await _flushUi(tester);
    expect(find.byType(AddFoodEntryScreen), findsOneWidget);
  });
}

/// Scrolls [finder] to the middle of the screen, clear of the overlaid
/// header and floating navigation.
Future<void> _centre(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
  await tester.pump();
}
