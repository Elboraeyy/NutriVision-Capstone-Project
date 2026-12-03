import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/theme/app_colors.dart';
import 'package:nutrivision_capstone_project/core/theme/app_progress_colors.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/plan_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/widgets/meal_plan_widgets.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/widgets/food_diary_widgets.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/domain/entities/water_intake.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/presentation/widgets/water_progress_card.dart';

// Progress colours by how close the value is to its goal (owner request,
// 2026-12-03). Plan: agents/tests/features/shared-ui.md.

void main() {
  group('AppProgressColors.of', () {
    test('green, then amber, orange near the goal, red over it', () {
      expect(AppProgressColors.of(0, 100), AppColors.green);
      expect(AppProgressColors.of(59, 100), AppColors.green);
      expect(AppProgressColors.of(60, 100), AppProgressColors.amber);
      expect(AppProgressColors.of(84, 100), AppProgressColors.amber);
      expect(AppProgressColors.of(85, 100), AppProgressColors.orange);
      expect(AppProgressColors.of(100, 100), AppProgressColors.orange);
      expect(AppProgressColors.of(101, 100), AppProgressColors.over);
    });

    test('text shades follow the same steps and stay readable', () {
      expect(AppProgressColors.textOf(10, 100), AppColors.green);
      expect(AppProgressColors.textOf(70, 100), AppProgressColors.amberText);
      expect(AppProgressColors.textOf(90, 100), AppProgressColors.orangeText);
      expect(AppProgressColors.textOf(120, 100), AppProgressColors.overText);
      // At least 4.5:1 on the cream and surface-green cards.
      for (final text in [
        AppProgressColors.amberText,
        AppProgressColors.orangeText,
        AppProgressColors.overText,
      ]) {
        for (final card in [AppColors.cream, AppColors.surfaceGreen]) {
          final light = card.computeLuminance();
          final dark = text.computeLuminance();
          expect((light + .05) / (dark + .05), greaterThanOrEqualTo(4.5));
        }
      }
    });

    test('no goal stays in the base colour', () {
      expect(AppProgressColors.of(50, 0), AppColors.green);
      expect(
        AppProgressColors.of(50, 0, base: AppColors.darkGreen),
        AppColors.darkGreen,
      );
    });
  });

  testWidgets('the draft daily totals colour each macro by its target', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: PlannedNutritionCard(
              title: 'Draft daily totals',
              nutrition: PlanNutrition(
                calories: 1840,
                targetCalories: 2070,
                proteinGrams: 91,
                targetProteinGrams: 155,
                carbsGrams: 260,
                targetCarbsGrams: 207,
                fatGrams: 49,
                targetFatGrams: 69,
              ),
            ),
          ),
        ),
      ),
    );

    Color? barColor(String label) {
      final tile = find.ancestor(
        of: find.text(label),
        matching: find.bySemanticsLabel(RegExp('^$label ')),
      );
      final bar = tester.widget<LinearProgressIndicator>(
        find.descendant(
          of: tile.first,
          matching: find.byType(LinearProgressIndicator),
        ),
      );
      return bar.valueColor?.value ?? bar.color;
    }

    expect(barColor('Protein'), AppColors.darkGreen); // 59 %: base
    expect(barColor('Carbs'), AppProgressColors.over); // 126 %
    expect(barColor('Fat'), AppProgressColors.amber); // 71 %
  });

  // Owner report, 2026-12-03: the diary ring stayed green over the goal.
  testWidgets('the diary ring and its number turn red over the goal', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: DiaryIntakeCard(
              intake: DiaryIntake(
                consumedCalories: 2247,
                goalCalories: 2000,
                protein: 141,
                proteinGoal: 142,
                carbs: 96,
                carbsGoal: 200,
                fat: 145,
                fatGoal: 76,
              ),
            ),
          ),
        ),
      ),
    );

    expect(
      tester.widget<Text>(find.text('2,247')).style?.color,
      AppProgressColors.overText,
    );
    // What is left or over shows under each macro (owner request,
    // 2026-12-03).
    expect(find.text('1 g left'), findsOneWidget);
    expect(find.text('104 g left'), findsOneWidget);
    expect(find.text('69 g over'), findsOneWidget);
    final ring = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(ring.color, AppProgressColors.over);
  });

  // Owner request, 2026-12-03: water follows the same colours.
  testWidgets('the water tracker card colours its number and bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              height: 260,
              child: WaterProgressCard(
                water: WaterIntake(
                  consumedMl: 3000,
                  goalMl: 3000,
                  date: '2026-12-03',
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(
      tester.widget<Text>(find.text('3,000')).style?.color,
      AppProgressColors.orangeText,
    );
    final filled = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.color == AppProgressColors.orange);
    expect(filled, hasLength(8));
  });
}
