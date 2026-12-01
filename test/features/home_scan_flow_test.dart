// Home "Scan a meal" flow. Plan: agents/tests/features/home_scan_flow.md.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/analyzing_meal_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/camera_scanner_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_details_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_screen.dart';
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

void main() {
  for (final (size, scale, notch) in const [
    (Size(320, 568), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(390, 844), 1.3, true),
    (Size(430, 932), 1.0, true),
  ]) {
    testWidgets(
      'Scan a meal opens the scanner and the scan flow reaches review '
      '(${size.width.toInt()}×${size.height.toInt()} @ $scale'
      '${notch ? ', notch' : ''})',
      (tester) async {
        await _launchHome(tester, size, textScale: scale, notch: notch);
        expect(find.byType(HomeScreen), findsOneWidget);

        await tester.tap(
          find.bySemanticsLabel('Scan a meal').first,
          warnIfMissed: false,
        );
        await _flushUi(tester);
        expect(find.byType(CameraScannerScreen), findsOneWidget);

        await tester.ensureVisible(find.text('Take photo'));
        await tester.pump();
        await tester.tap(find.text('Take photo'));
        // The capture button finishes its press morph before navigating.
        await tester.pump(const Duration(milliseconds: 200));
        await _flushUi(tester);
        expect(find.byType(AnalyzingMealScreen), findsOneWidget);

        await tester.ensureVisible(find.text('Continue to review'));
        await tester.tap(find.text('Continue to review'));
        await _flushUi(tester);
        expect(find.byType(MealScreen), findsOneWidget);
        expect(
          find.text('AI results & review · Not yet in your diary'),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Review meal details'));
        await tester.pump();
        await tester.tap(find.text('Review meal details'));
        await _flushUi(tester);
        expect(find.byType(MealDetailsScreen), findsOneWidget);
        expect(find.text('Confirm & save'), findsOneWidget);
      },
    );
  }

  testWidgets('the empty Recently logged card also opens the scanner', (
    tester,
  ) async {
    await _launchHome(tester, const Size(390, 844));
    final empty = find.text('No meals logged yet today');
    await tester.ensureVisible(empty);
    await tester.tap(empty);
    await _flushUi(tester);
    expect(find.byType(CameraScannerScreen), findsOneWidget);
  });
}
