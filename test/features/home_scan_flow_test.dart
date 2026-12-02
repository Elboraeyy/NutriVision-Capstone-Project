// Home "Scan a meal" flow with the AI photo analysis. Plan:
// agents/tests/features/meal_photo_scan.md.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_scan_exception.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/analyzing_meal_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/camera_scanner_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_details_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_screen.dart';
import 'package:nutrivision_capstone_project/main.dart';

import 'fakes/meal_scan_fakes.dart';

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _launchHome(
  WidgetTester tester,
  Size size, {
  required FakeMealPhotoPicker picker,
  required FakeMealScanRemote remote,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  AppRouter.router.go('/home');
  await tester.pumpWidget(
    NutriVisionApp(mealPhotoPicker: picker, mealScanRemoteDataSource: remote),
  );
  await _flushUi(tester);
}

Future<void> _openScanner(WidgetTester tester) async {
  expect(find.byType(HomeScreen), findsOneWidget);
  await tester.tap(
    find.bySemanticsLabel('Scan a meal').first,
    warnIfMissed: false,
  );
  await _flushUi(tester);
  expect(find.byType(CameraScannerScreen), findsOneWidget);
}

Future<void> _takePhoto(WidgetTester tester) async {
  // Centered, clear of the overlaid header.
  await Scrollable.ensureVisible(
    tester.element(find.text('Take photo')),
    alignment: .5,
  );
  await tester.pump();
  await tester.tap(find.text('Take photo'));
  // The capture button finishes its press morph before it reacts.
  await tester.pump(const Duration(milliseconds: 200));
  await _flushUi(tester);
}

void main() {
  late FakeMealPhotoPicker picker;
  late FakeMealScanRemote remote;

  setUp(() {
    picker = FakeMealPhotoPicker();
    remote = FakeMealScanRemote();
  });

  for (final size in const [Size(320, 568), Size(390, 844)]) {
    testWidgets(
      'the photo is analyzed once allowed and the estimate reaches review '
      '(${size.width.toInt()}×${size.height.toInt()})',
      (tester) async {
        await _launchHome(tester, size, picker: picker, remote: remote);
        await _openScanner(tester);

        await _takePhoto(tester);
        // Nothing is picked or sent before the user allows it.
        expect(find.text('Send this photo to an AI service?'), findsOneWidget);
        expect(picker.sources, isEmpty);
        expect(remote.requests, isEmpty);

        // The answer is held back so the Analyzing screen can be seen.
        final answer = remote.gate = Completer<void>();
        await tester.tap(find.text('Allow and continue'));
        await _flushUi(tester);
        expect(find.byType(AnalyzingMealScreen), findsOneWidget);
        expect(remote.requests, hasLength(1));

        // Review opens by itself once the estimate is ready, in place of the
        // Analyzing screen: nothing is tapped.
        answer.complete();
        await _flushUi(tester);
        // Let the page transition finish.
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(MealScreen), findsOneWidget);
        expect(find.byType(AnalyzingMealScreen), findsNothing);
        expect(
          find.text('Review the AI results · Not saved yet'),
          findsOneWidget,
        );
        expect(find.text('Chicken and rice bowl'), findsOneWidget);
        expect(find.text('Grilled chicken'), findsOneWidget);
        expect(find.text('White rice'), findsOneWidget);
        expect(
          find.textContaining('Estimated from your photo'),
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

  testWidgets('going back from the review returns to the scanner', (
    tester,
  ) async {
    await _launchHome(
      tester,
      const Size(390, 844),
      picker: picker,
      remote: remote,
    );
    await _openScanner(tester);
    await _takePhoto(tester);
    await tester.tap(find.text('Allow and continue'));
    await _flushUi(tester);
    await _flushUi(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MealScreen), findsOneWidget);

    AppRouter.router.pop();
    await _flushUi(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CameraScannerScreen), findsOneWidget);
    expect(find.byType(AnalyzingMealScreen), findsNothing);
    expect(find.byType(MealScreen), findsNothing);
  });

  testWidgets('"Not now" sends nothing and the scanner stays open', (
    tester,
  ) async {
    await _launchHome(
      tester,
      const Size(390, 844),
      picker: picker,
      remote: remote,
    );
    await _openScanner(tester);

    await _takePhoto(tester);
    await tester.tap(find.text('Not now'));
    await _flushUi(tester);

    expect(find.byType(CameraScannerScreen), findsOneWidget);
    expect(find.byType(AnalyzingMealScreen), findsNothing);
    expect(picker.sources, isEmpty);
    expect(remote.requests, isEmpty);
  });

  testWidgets('after allowing once, the next scan does not ask again', (
    tester,
  ) async {
    await _launchHome(
      tester,
      const Size(390, 844),
      picker: picker,
      remote: remote,
    );
    await _openScanner(tester);
    await _takePhoto(tester);
    // Held back, so the analysis can be cancelled before review opens.
    final answer = remote.gate = Completer<void>();
    await tester.tap(find.text('Allow and continue'));
    await _flushUi(tester);
    expect(find.byType(AnalyzingMealScreen), findsOneWidget);

    await tester.ensureVisible(find.text('Cancel analysis'));
    await tester.pump();
    await tester.tap(find.text('Cancel analysis'));
    await _flushUi(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AnalyzingMealScreen), findsNothing);
    expect(find.byType(CameraScannerScreen), findsOneWidget);

    await _takePhoto(tester);
    expect(find.text('Send this photo to an AI service?'), findsNothing);
    expect(find.byType(AnalyzingMealScreen), findsOneWidget);
    expect(remote.requests, hasLength(2));

    // Let the held answer finish so no timer is left running.
    answer.complete();
    await _flushUi(tester);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets(
    'a photo that is not food returns to the scanner with a message',
    (tester) async {
      remote.error = const MealScanException(MealScanFailure.notFood);
      await _launchHome(
        tester,
        const Size(390, 844),
        picker: picker,
        remote: remote,
      );
      await _openScanner(tester);
      await _takePhoto(tester);
      await tester.tap(find.text('Allow and continue'));
      await _flushUi(tester);
      // The Analyzing screen closes itself when the analysis failed.
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(CameraScannerScreen), findsOneWidget);
      expect(find.byType(AnalyzingMealScreen), findsNothing);
      expect(
        find.text(
          'That doesn’t look like a meal. Try another photo of your food.',
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets('an unavailable AI service says so and offers manual logging', (
    tester,
  ) async {
    remote.error = const MealScanException(MealScanFailure.unavailable);
    await _launchHome(
      tester,
      const Size(390, 844),
      picker: picker,
      remote: remote,
    );
    await _openScanner(tester);
    await _takePhoto(tester);
    await tester.tap(find.text('Allow and continue'));
    await _flushUi(tester);

    expect(find.textContaining('log food manually'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a denied camera is explained on the scanner', (tester) async {
    picker.error = const MealScanException(MealScanFailure.permissionDenied);
    await _launchHome(
      tester,
      const Size(390, 844),
      picker: picker,
      remote: remote,
    );
    await _openScanner(tester);
    await _takePhoto(tester);
    await tester.tap(find.text('Allow and continue'));
    await _flushUi(tester);

    expect(find.byType(CameraScannerScreen), findsOneWidget);
    expect(find.textContaining('camera or photo access'), findsOneWidget);
    expect(remote.requests, isEmpty);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the empty Recently logged card also opens the scanner', (
    tester,
  ) async {
    await _launchHome(
      tester,
      const Size(390, 844),
      picker: picker,
      remote: remote,
    );
    final empty = find.text('No meals logged yet today');
    await tester.ensureVisible(empty);
    await tester.tap(empty);
    await _flushUi(tester);
    expect(find.byType(CameraScannerScreen), findsOneWidget);
  });
}
