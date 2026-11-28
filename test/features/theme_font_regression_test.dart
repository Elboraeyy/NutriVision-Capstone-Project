import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/main.dart';

/// Every piece of text must carry a font family. A bare `RichText` without
/// the theme's default text style has none and falls back to the platform
/// font instead of PlusJakartaSans (icons carry MaterialIcons).
List<String> _textWithoutFontFamily(WidgetTester tester) {
  final offenders = <String>[];
  for (final element in find.byType(RichText).evaluate()) {
    final widget = element.widget as RichText;
    if (widget.text.style?.fontFamily == null) {
      offenders.add(widget.text.toPlainText());
    }
  }
  return offenders;
}

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _launch(WidgetTester tester, String location) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  AppRouter.router.go(location);
  await tester.pumpWidget(const NutriVisionApp());
  await _flushUi(tester);
}

void main() {
  for (final route in [
    '/home',
    '/meal-plan',
    '/discover',
    '/progress',
    '/profile',
  ]) {
    testWidgets('all text on $route uses the theme font family', (
      tester,
    ) async {
      await _launch(tester, route);

      expect(find.byType(RichText), findsWidgets);
      expect(_textWithoutFontFamily(tester), isEmpty);
    });
  }

  testWidgets('meal saved sheet text uses the theme font family', (
    tester,
  ) async {
    await _launch(tester, '/home');

    final addToDiary = find.text('Add to diary');
    expect(addToDiary, findsOneWidget);
    // Centre the button so the floating navigation bar does not cover it.
    await Scrollable.ensureVisible(tester.element(addToDiary), alignment: .5);
    await tester.pump();
    await tester.tap(addToDiary);
    await _flushUi(tester);

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(_textWithoutFontFamily(tester), isEmpty);
  });
}
