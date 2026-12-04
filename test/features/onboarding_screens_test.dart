import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/features/onboarding/presentation/bloc/onboarding_bloc.dart';
import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/screens/allergies_screen.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/widgets/onboarding_widgets.dart';
import 'package:nutrivision_capstone_project/main.dart';

// Your Goal (206:5513), Food Preferences (206:5440), Allergies (206:5372).
// Plan: agents/tests/features/onboarding.md.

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

void main() {
  testWidgets('the header puts the step and progress above the title', (
    tester,
  ) async {
    await _launch(tester, '/onboarding/goal');

    final step = tester.getRect(find.text('STEP 1 OF 5'));
    final bar = tester.getRect(find.byType(OnboardingProgressBar));
    final title = tester.getRect(find.text('Your goal'));
    final back = tester.getRect(find.text('Back'));

    expect(bar.left, greaterThan(step.right));
    expect(step.bottom, lessThanOrEqualTo(title.top));
    expect(step.top, greaterThanOrEqualTo(back.bottom));
    expect(title.left, step.left, reason: 'left-aligned like Figma');
    expect(find.bySemanticsLabel('Step 1 of 5'), findsOneWidget);
  });

  testWidgets('goal cards announce the selected goal', (tester) async {
    await _launch(tester, '/onboarding/goal');
    final card = find.widgetWithText(OnboardingGoalOption, 'Lose Weight');

    expect(tester.getSemantics(card), containsSemantics(isSelected: false));

    await tester.tap(card);
    await tester.pump();

    expect(
      tester.getSemantics(card),
      containsSemantics(isSelected: true, isButton: true),
    );
    expect(
      tester.widget<OnboardingGoalOption>(card).selected,
      isTrue,
      reason: 'the shared OnboardingBloc state drives the card',
    );
  });

  testWidgets('chips report selection and the skip link is 44 pt', (
    tester,
  ) async {
    await _launch(tester, '/onboarding/preferences');
    final oats = find.widgetWithText(OnboardingChoiceChip, 'Oats');

    await tester.tap(oats);
    await tester.pump();

    expect(tester.getSemantics(oats), containsSemantics(isSelected: true));
    final skip = find.byType(OnboardingTextLink);
    expect(tester.getSize(skip).height, greaterThanOrEqualTo(44));
    expect(find.text('Add custom food'), findsOneWidget);
  });

  testWidgets('allergies: None sits with its explanation and clears picks', (
    tester,
  ) async {
    await _launch(tester, '/onboarding/allergies');
    final none = find.widgetWithText(OnboardingChoiceChip, 'None');
    final helper = find.text(
      'Choosing None clears the allergen selections above.',
    );

    expect(tester.getCenter(helper).dy, closeTo(tester.getCenter(none).dy, 12));

    await tester.tap(find.widgetWithText(OnboardingChoiceChip, 'Peanuts'));
    await tester.pump();
    await tester.tap(none);
    await tester.pump();

    expect(tester.widget<OnboardingChoiceChip>(none).selected, isTrue);
    expect(
      tester
          .widget<OnboardingChoiceChip>(
            find.widgetWithText(OnboardingChoiceChip, 'Peanuts'),
          )
          .selected,
      isFalse,
    );
    expect(find.byType(AllergiesScreen), findsOneWidget);
  });

  group('allergies: add one that is not listed (owner, 2026-12-03)', () {
    Finder chip(String label) =>
        find.widgetWithText(OnboardingChoiceChip, label);

    Future<void> addAllergy(WidgetTester tester, String name) async {
      final add = chip('Add allergy');
      await tester.ensureVisible(add);
      await tester.pump();
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), name);
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
    }

    OnboardingBloc bloc(WidgetTester tester) =>
        tester.element(find.byType(AllergiesScreen)).read<OnboardingBloc>();

    testWidgets('a typed allergy is added, selected, and clears None', (
      tester,
    ) async {
      await _launch(tester, '/onboarding/allergies');
      await tester.tap(chip('None'));
      await tester.pump();

      await addAllergy(tester, '  mustard ');

      expect(chip('Mustard'), findsOneWidget);
      expect(
        tester.widget<OnboardingChoiceChip>(chip('Mustard')).selected,
        isTrue,
      );
      expect(
        tester.widget<OnboardingChoiceChip>(chip('None')).selected,
        isFalse,
      );
      final profile = bloc(tester).state.profile;
      expect(profile.allergies, {'Mustard'});
      expect(profile.noAllergies, isFalse);

      // Tapping it again removes it.
      await tester.tap(chip('Mustard'));
      await tester.pump();
      expect(chip('Mustard'), findsNothing);
      expect(bloc(tester).state.profile.allergies, isEmpty);
    });

    testWidgets('a listed allergen typed again selects the listed chip', (
      tester,
    ) async {
      await _launch(tester, '/onboarding/allergies');

      await addAllergy(tester, 'dairy');

      expect(chip('Dairy'), findsNothing);
      expect(
        tester.widget<OnboardingChoiceChip>(chip('Milk')).selected,
        isTrue,
      );
      expect(bloc(tester).state.profile.allergies, {'Milk'});
    });

    testWidgets('an empty name is not added', (tester) async {
      await _launch(tester, '/onboarding/allergies');

      await addAllergy(tester, '   ');

      expect(find.text('Enter an allergy first.'), findsOneWidget);
      expect(bloc(tester).state.profile.allergies, isEmpty);
    });
  });

  testWidgets('the safety notice text has no hard line breaks', (tester) async {
    await _launch(tester, '/onboarding/allergies');

    final body = tester.widget<Text>(
      find.textContaining('We’ll keep these restrictions'),
    );
    expect(body.data, isNot(contains('\n')));
  });

  group('no overflow', () {
    for (final route in const [
      '/onboarding/goal',
      '/onboarding/preferences',
      '/onboarding/allergies',
      // Not in the Figma inventory, but they share the onboarding header.
      '/onboarding/profile',
      '/onboarding/targets',
    ]) {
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
