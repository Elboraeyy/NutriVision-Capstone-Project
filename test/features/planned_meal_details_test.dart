import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_details_screen.dart';

// Meal Details `mode=planned`: a planned, not yet eaten meal opened from the
// Meal Plan tab. Plan: agents/tests/features/meal_details.md.

LoggedMeal _planned() => LoggedMeal(
  id: 'planned_preview_m2_alt1@2026-06-01#1',
  name: 'Chicken & quinoa bowl',
  category: 'Lunch',
  timeLabel: 'Today · 12:30 PM',
  servingLabel: '1 serving · Planned',
  imageUrl: '',
  nutrition: MealNutrition.fromTotals(
    calories: 580,
    proteinGrams: 48,
    carbsGrams: 62,
    fatGrams: 16,
  ),
  foods: const [MealFoodItem(name: 'Chicken & quinoa bowl', amount: '1')],
  isEaten: false,
  plannedMealId: 'm2_alt1@2026-06-01#1',
);

Future<void> _open(
  WidgetTester tester, {
  LoggedMeal? meal,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: MealDetailsScreen(mode: 'planned', plannedMeal: meal),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('shows the planned meal read-only, without edit or delete', (
    tester,
  ) async {
    await _open(tester, meal: _planned());

    expect(find.text('Meal details'), findsOneWidget);
    expect(find.text('Planned · Today · 12:30 PM'), findsOneWidget);
    expect(find.text('Chicken & quinoa bowl'), findsWidgets);
    expect(find.text('Planned · Not in daily totals'), findsOneWidget);
    expect(find.text('1 serving · Planned'), findsOneWidget);
    expect(find.text('Edit entry'), findsNothing);
    expect(find.textContaining('Delete'), findsNothing);
    expect(find.textContaining('Use the check on Meal Plan'), findsOneWidget);
  });

  testWidgets('without a planned meal it explains that it is unavailable', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('This planned meal is unavailable.'), findsOneWidget);
    expect(find.text('Edit entry'), findsNothing);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, meal: _planned(), size: size, textScale: scale);
          expect(tester.takeException(), isNull);
          await tester.drag(
            find.byType(SingleChildScrollView),
            const Offset(0, -2000),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
