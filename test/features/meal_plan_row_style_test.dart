import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/theme/app_colors.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/planned_meal.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/widgets/meal_plan_widgets.dart';

// Meal plan rows: one colour for every meal, and the eaten check drawn like
// the selected goal (owner request, 2026-12-03). Plan:
// agents/tests/features/meal_plan.md.

PlannedMeal _meal(
  String id,
  String type, {
  bool logged = false,
  double servings = 1,
}) => PlannedMeal(
  id: id,
  type: type,
  time: '8:00 AM',
  title: '$type bowl',
  calories: 400,
  protein: '20g',
  carbs: '40g',
  fat: '10g',
  imageUrl: '',
  allergens: 'No declared allergens',
  tileColorHex: 0xFFF2D7C8,
  isLogged: logged,
  servings: servings,
);

Future<void> _pumpRows(WidgetTester tester, List<PlannedMeal> meals) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Column(
          children: [
            for (final meal in meals)
              PlannedMealRow(
                meal: meal,
                color: plannedMealCardColor,
                onTap: () {},
                onLogMeal: () {},
              ),
          ],
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

/// The colour of the row that shows [title].
Color? _rowColor(WidgetTester tester, String title) {
  final row = find.ancestor(
    of: find.text(title),
    matching: find.byType(PlannedMealRow),
  );
  return tester
      .widget<Material>(
        find.descendant(of: row, matching: find.byType(Material)).first,
      )
      .color;
}

Finder _checkIn(String title) => find.descendant(
  of: find.ancestor(
    of: find.text(title),
    matching: find.byType(PlannedMealRow),
  ),
  matching: find.byIcon(Icons.check_rounded),
);

void main() {
  testWidgets('every planned meal has the same colour', (tester) async {
    await _pumpRows(tester, [
      _meal('m1', 'Breakfast'),
      _meal('m2', 'Lunch'),
      _meal('m3', 'Dinner'),
      _meal('m4', 'Snack'),
    ]);

    for (final type in ['Breakfast', 'Lunch', 'Dinner', 'Snack']) {
      expect(_rowColor(tester, '$type bowl'), AppColors.surfaceGreen);
    }
  });

  testWidgets('a meal not eaten shows an empty circle', (tester) async {
    await _pumpRows(tester, [_meal('m1', 'Breakfast')]);

    expect(_checkIn('Breakfast bowl'), findsNothing);
  });

  testWidgets('an eaten meal is dark with a lime check, like a chosen goal', (
    tester,
  ) async {
    await _pumpRows(tester, [
      _meal('m1', 'Breakfast', logged: true),
      _meal('m2', 'Lunch'),
    ]);

    expect(_rowColor(tester, 'Breakfast bowl'), AppColors.green);
    final check = tester.widget<Icon>(_checkIn('Breakfast bowl'));
    expect(check.color, AppColors.lime);
    expect(
      tester.widget<Text>(find.text('Breakfast bowl')).style?.color,
      AppColors.cream,
    );
    // The other meal keeps the shared colour.
    expect(_rowColor(tester, 'Lunch bowl'), AppColors.surfaceGreen);
  });

  // Audit improvement, 2026-12-03: a portion other than one serving shows.
  testWidgets('the row shows a portion other than one serving', (tester) async {
    await _pumpRows(tester, [
      _meal('m1', 'Lunch', servings: 1.5),
      _meal('m2', 'Dinner'),
    ]);

    expect(find.textContaining('1.5 servings'), findsOneWidget);
    expect(find.textContaining('serving'), findsOneWidget);
  });
}
