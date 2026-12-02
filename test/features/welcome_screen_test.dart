import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/welcome/presentation/screens/welcome_screen.dart';

// Welcome (Figma 206:5696). Plan: agents/tests/features/welcome.md.

Future<List<String>> _pump(
  WidgetTester tester, {
  Size size = const Size(390, 900),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final taps = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: WelcomeScreen(
        onSignUp: () => taps.add('sign-up'),
        onSignIn: () => taps.add('sign-in'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return taps;
}

void main() {
  testWidgets('shows the Figma content', (tester) async {
    await _pump(tester);

    for (final text in [
      'NutriVision',
      'A little clarity. Every day.',
      'Eat well. Feel good.',
      'Find your balance.',
      'Log your meals, understand your nutrition, and discover food that '
          'fits your life.',
      'Scan meals',
      'Find recipes',
      'Your goals',
      'Sign Up',
      'Sign In',
      'Your preferences. Your pace.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('the actions are buttons that call their callbacks', (
    tester,
  ) async {
    final taps = await _pump(tester);

    expect(
      tester.getSemantics(find.text('Sign Up')),
      containsSemantics(isButton: true),
    );

    await tester.tap(find.text('Sign Up'));
    await tester.tap(find.text('Sign In'));

    expect(taps, ['sign-up', 'sign-in']);
  });

  testWidgets('the footer stays above the bottom safe area', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetPadding);
    await _pump(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();

    final footer = tester.getRect(find.text('Your preferences. Your pace.'));
    expect(footer.bottom, lessThanOrEqualTo(900 - 34));
  });

  testWidgets('labels are not clipped at a large text size', (tester) async {
    await _pump(tester, textScale: 1.3);

    for (final label in ['Scan meals', 'Find recipes', 'Your goals']) {
      final text = tester.widget<Text>(find.text(label));
      expect(text.maxLines, isNull, reason: label);
    }
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _pump(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
