import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/widgets/goals_preferences_widgets.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/services/nutrition_target_calculator.dart';

// Owner review, 2026-12-04: targets felt far too high (2,720 kcal and 218 g
// of protein to build muscle). Protein now follows body weight (1.2 to
// 2.2 g/kg), the surplus or deficit is a share of the user's own needs, and
// the floors depend on sex. Plan: agents/tests/features/onboarding.md.
void main() {
  OnboardingProfile profile({
    required String goal,
    String gender = 'Male',
    int age = 22,
    double height = 175,
    double weight = 75,
    String? activity = 'Moderately active',
  }) => OnboardingProfile(
    goal: goal,
    gender: gender,
    age: age,
    heightCm: height,
    weightKg: weight,
    activityLevel: activity,
  );

  test('building muscle is a small surplus with 1.8 g/kg of protein', () {
    final t = NutritionTargetCalculator.calculate(
      profile(goal: 'Build muscle'),
    );
    // Maintenance 2,608 kcal + 7%.
    expect(t.calories, 2790);
    expect(t.proteinGrams, 135);
    expect(t.fatGrams, greaterThanOrEqualTo(60)); // at least 0.8 g/kg
    expect(
      t.proteinGrams * 4 + t.carbsGrams * 4 + t.fatGrams * 9,
      closeTo(t.calories, 12),
    );
  });

  test('protein stays between 1.2 and 2.2 g/kg for every goal', () {
    for (final goal in const [
      'Lose weight',
      'Maintain weight',
      'Gain weight',
      'Build muscle',
      'Eat healthier',
    ]) {
      for (final activity in const ['Sedentary', 'Very active']) {
        final t = NutritionTargetCalculator.calculate(
          profile(goal: goal, activity: activity),
        );
        final perKg = t.proteinGrams / 75;
        expect(perKg, inInclusiveRange(1.2, 2.2), reason: '$goal $activity');
      }
    }
  });

  test('losing weight is a share of needs, above a safe floor', () {
    final t = NutritionTargetCalculator.calculate(
      profile(
        goal: 'Lose weight',
        gender: 'Female',
        age: 30,
        height: 160,
        weight: 80,
        activity: 'Sedentary',
      ),
    );
    // Maintenance 1,787 kcal − 18%; protein from a healthy reference weight.
    expect(t.calories, 1470);
    expect(t.proteinGrams, 115);

    final small = NutritionTargetCalculator.calculate(
      profile(
        goal: 'Lose weight',
        gender: 'Female',
        age: 60,
        height: 150,
        weight: 45,
        activity: 'Sedentary',
      ),
    );
    expect(small.calories, 1200);
    final smallMan = NutritionTargetCalculator.calculate(
      profile(
        goal: 'Lose weight',
        age: 70,
        height: 155,
        weight: 50,
        activity: 'Sedentary',
      ),
    );
    expect(smallMan.calories, 1500);
  });

  test('an unknown activity level counts as lightly active', () {
    final unknown = NutritionTargetCalculator.calculate(
      profile(goal: 'Maintain weight', activity: null),
    );
    final light = NutritionTargetCalculator.calculate(
      profile(goal: 'Maintain weight', activity: 'Lightly active'),
    );
    expect(unknown.calories, light.calories);
  });

  test('the target explains itself', () {
    final explanation = NutritionTargetCalculator.explain(
      profile(goal: 'Build muscle'),
    );
    expect(explanation, isNotNull);
    expect(explanation, contains('2,608'));
    expect(explanation, contains('+7%'));
  });

  testWidgets('Goals & preferences shows the explanation, not for custom '
      'targets', (tester) async {
    Widget card({required bool custom}) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: YourDailyTargetsCard(
            calories: 2790,
            proteinGrams: 135,
            carbsGrams: 330,
            fatGrams: 78,
            waterMl: 2450,
            isCustom: custom,
            onEditField: (_, _, _, _) {},
            onResetAuto: () {},
            explanation: 'Your needs ≈ 2,608 kcal a day.',
          ),
        ),
      ),
    );
    await tester.pumpWidget(card(custom: false));
    expect(find.text('Your needs ≈ 2,608 kcal a day.'), findsOneWidget);

    await tester.pumpWidget(card(custom: true));
    expect(find.text('Your needs ≈ 2,608 kcal a day.'), findsNothing);
  });
}
