import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/screens/sign_up_screen.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/widgets/auth_link_text.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/widgets/sign_up_widgets.dart';
import 'package:nutrivision_capstone_project/main.dart';

// Sign In (206:5590) and Sign Up (206:5632). Plan: agents/tests/features/auth.md.

Future<void> _launch(
  WidgetTester tester,
  String location, {
  Size size = const Size(390, 900),
  double textScale = 1.0,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  AppRouter.router.go(location);
  await tester.pumpWidget(const NutriVisionApp());
  await _flush(tester);
}

Future<void> _flush(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _rich(String text) => find.textContaining(text, findRichText: true);

void main() {
  group('Sign In', () {
    testWidgets('shows the Figma content', (tester) async {
      await _launch(tester, '/sign-in');

      for (final text in [
        'Back',
        'YOUR ACCOUNT',
        'Good to see you again.',
        'Your food, your goals, your everyday balance.',
        'Email',
        'Password',
        'Forgot password?',
        'Sign In',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(_rich('New to NutriVision?'), findsOneWidget);
    });

    testWidgets('links use the dark green theme style, not red serif', (
      tester,
    ) async {
      await _launch(tester, '/sign-in');

      final link = tester.widget<Text>(find.text('Forgot password?'));
      expect(link.style?.fontFamily, isNull);
      expect(link.style?.decoration, isNull);
      expect(find.byType(AuthLinkText), findsOneWidget);
    });

    testWidgets('the footer is a 44 pt button that opens Sign Up', (
      tester,
    ) async {
      await _launch(tester, '/sign-in');

      final footer = find.byType(AuthFooterLink);
      expect(tester.getSize(footer).height, greaterThanOrEqualTo(44));
      await tester.ensureVisible(footer);
      await tester.tap(footer);
      await _flush(tester);

      expect(find.byType(SignUpScreen), findsOneWidget);
    });
  });

  group('Sign Up', () {
    testWidgets('shows the Figma content', (tester) async {
      await _launch(tester, '/sign-up');

      for (final text in [
        'YOUR ACCOUNT',
        'A fresh start, for you.',
        'Create your account. Make room for better habits.',
        'Name',
        'Email',
        'Password',
        'Use at least 8 characters with a letter and a number.',
        'Confirm password',
        'Personal details come later, and they’re optional.',
        'Create account',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(_rich('Terms of Service'), findsOneWidget);
      expect(_rich('Already have an account?'), findsOneWidget);
    });

    testWidgets('confirm password shows whether the passwords match', (
      tester,
    ) async {
      await _launch(tester, '/sign-up');
      final fields = find.byType(TextFormField);

      expect(find.byType(PasswordMatchHint), findsNothing);

      await tester.enterText(fields.at(2), 'Password1');
      await tester.enterText(fields.at(3), 'Password2');
      await tester.pump();
      expect(find.text('Passwords must match.'), findsOneWidget);

      await tester.enterText(fields.at(3), 'Password1');
      await tester.pump();
      expect(find.text('Passwords match. You’re ready to go.'), findsOneWidget);
    });

    testWidgets('a valid email swaps the mail icon for a check', (
      tester,
    ) async {
      await _launch(tester, '/sign-up');
      final email = find.byType(TextFormField).at(1);

      expect(find.byIcon(Icons.mail_outline), findsOneWidget);

      await tester.enterText(email, 'maya@example.com');
      await tester.pump();

      expect(find.byIcon(Icons.mail_outline), findsNothing);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('the terms row toggles and reports its checked state', (
      tester,
    ) async {
      await _launch(tester, '/sign-up');
      final terms = find.byType(TermsAgreement);

      expect(tester.getSemantics(terms), containsSemantics(isChecked: false));

      await tester.ensureVisible(terms);
      await tester.tap(terms);
      await tester.pump();

      expect(tester.getSemantics(terms), containsSemantics(isChecked: true));
    });

    testWidgets('the footer opens Sign In', (tester) async {
      await _launch(tester, '/sign-up');

      final footer = find.byType(AuthFooterLink);
      await tester.ensureVisible(footer);
      // Apply the scroll before tapping (the Google button made the form
      // slightly taller than a 900 pt screen).
      await tester.pump();
      await tester.tap(footer);
      await _flush(tester);

      expect(find.byType(SignInScreen), findsOneWidget);
    });
  });

  testWidgets('large text keeps the eyebrow below the back action', (
    tester,
  ) async {
    await _launch(tester, '/sign-up', textScale: 1.3);

    final back = tester.getRect(find.text('Back'));
    final eyebrow = tester.getRect(find.text('YOUR ACCOUNT'));
    expect(eyebrow.top, greaterThanOrEqualTo(back.bottom));
  });

  group('no overflow', () {
    for (final route in ['/sign-in', '/sign-up']) {
      for (final size in const [
        Size(320, 568),
        Size(390, 844),
        Size(430, 932),
      ]) {
        for (final scale in const [1.0, 1.3]) {
          testWidgets('$route ${size.width.toInt()}×${size.height.toInt()} '
              '@ $scale', (tester) async {
            await _launch(tester, route, size: size, textScale: scale);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  });
}
