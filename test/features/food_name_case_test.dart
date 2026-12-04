import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/scanned_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';

// Owner request, 2026-12-03: food names from a scan or typed by hand start
// with a capital letter ("penne pasta" → "Penne pasta"), like recipe
// ingredients. Plan: agents/tests/features/meal_review.md.
void main() {
  late MealsBloc bloc;

  setUp(() {
    final repository = InMemoryMealsRepository(seedDefaultIfEmpty: false);
    bloc = MealsBloc(
      getRecentMeals: GetRecentMeals(repository),
      saveMeal: SaveMeal(repository),
      deleteMeal: DeleteMeal(repository),
      mealsRepository: repository,
    );
  });

  tearDown(() => bloc.close());

  test('scanned foods and the meal name start with a capital', () async {
    bloc.add(
      const MealScanResultReady(
        ScannedMeal(
          name: 'pastitsio',
          items: [
            ScannedFood(
              name: 'penne pasta',
              grams: 150,
              calories: 230,
              protein: 8,
              carbs: 46,
              fat: 1,
            ),
            ScannedFood(
              name: 'béchamel sauce',
              grams: 80,
              calories: 120,
              protein: 3,
              carbs: 7,
              fat: 9,
            ),
          ],
        ),
      ),
    );
    final state = await bloc.stream.firstWhere((s) => s.draft != null);

    expect(state.draft!.name, 'Pastitsio');
    expect(state.draft!.foods.map((f) => f.name), [
      'Penne pasta',
      'Béchamel sauce',
    ]);
  });

  test('a food added or renamed by hand starts with a capital', () async {
    bloc.add(const MealManualDraftStarted());
    bloc.add(
      const MealDraftFoodAdded(
        MealFoodItem(
          name: 'ground beef',
          amount: '100',
          caloriesPer100g: 250,
          proteinPer100g: 26,
          carbsPer100g: 0,
          fatPer100g: 17,
        ),
      ),
    );
    var state = await bloc.stream.firstWhere(
      (s) => s.draft?.foods.isNotEmpty ?? false,
    );
    expect(state.draft!.foods.single.name, 'Ground beef');

    bloc.add(const MealDraftFoodUpdated(index: 0, name: 'lean beef'));
    state = await bloc.stream.firstWhere(
      (s) => s.draft!.foods.single.name != 'Ground beef',
    );
    expect(state.draft!.foods.single.name, 'Lean beef');
  });
}
