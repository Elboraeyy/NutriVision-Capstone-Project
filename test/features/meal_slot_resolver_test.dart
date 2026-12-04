import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/services/meal_slot_resolver.dart';

// Owner decision, 2026-12-04: the meal type follows the order of the user's
// meals, not the clock, because people sleep at different hours. Plan:
// agents/tests/features/food_diary.md.

LoggedMeal _meal(String category, DateTime at, {bool eaten = true}) =>
    LoggedMeal(
      id: '$category-$at',
      name: category,
      category: category,
      timeLabel: '',
      servingLabel: '',
      imageUrl: '',
      nutrition: MealNutrition.fromTotals(
        calories: 400,
        proteinGrams: 20,
        carbsGrams: 40,
        fatGrams: 15,
      ),
      foods: const [],
      isEaten: eaten,
      loggedAt: at,
    );

void main() {
  DateTime at(int day, int hour, [int minute = 0]) =>
      DateTime(2026, 12, day, hour, minute);

  test('the first meal after sleeping is breakfast, at any hour', () {
    // Went to bed at 6 AM after a 4 AM dinner, wakes at 3 PM.
    final meals = [_meal('Dinner', at(4, 4))];
    expect(MealSlotResolver.nextSlot(meals, at(4, 15)), 'Breakfast');
  });

  test('then lunch, then dinner, then snacks', () {
    final meals = [_meal('Breakfast', at(4, 15))];
    expect(MealSlotResolver.nextSlot(meals, at(4, 19)), 'Lunch');

    meals.add(_meal('Lunch', at(4, 19)));
    // Dinner at 12:30 AM the next calendar day is the same eating day.
    expect(MealSlotResolver.nextSlot(meals, at(5, 0, 30)), 'Dinner');

    meals.add(_meal('Dinner', at(5, 0, 30)));
    expect(MealSlotResolver.nextSlot(meals, at(5, 3)), 'Snack');
    // Six hours without eating is sleep: a new day starts.
    expect(MealSlotResolver.nextSlot(meals, at(5, 9)), 'Breakfast');
  });

  test('a snack does not move the order on', () {
    final meals = [_meal('Breakfast', at(4, 9)), _meal('Snack', at(4, 11))];
    expect(MealSlotResolver.nextSlot(meals, at(4, 13)), 'Lunch');
  });

  test('a skipped meal does not come back: after dinner it is a snack', () {
    final meals = [_meal('Dinner', at(4, 20))];
    expect(MealSlotResolver.nextSlot(meals, at(4, 22)), 'Snack');
  });

  test('planned or saved entries and later meals do not count', () {
    final meals = [
      _meal('Breakfast', at(4, 9), eaten: false),
      _meal('Lunch', at(4, 14)),
    ];
    // Adding something eaten at 10 AM: only what came before counts.
    expect(MealSlotResolver.nextSlot(meals, at(4, 10)), 'Breakfast');
  });

  test('with nothing ever logged, the clock decides', () {
    expect(MealSlotResolver.nextSlot(const [], at(4, 8)), 'Breakfast');
    expect(MealSlotResolver.nextSlot(const [], at(4, 13)), 'Lunch');
    expect(MealSlotResolver.nextSlot(const [], at(4, 19)), 'Dinner');
    expect(MealSlotResolver.nextSlot(const [], at(4, 2)), 'Snack');
  });

  test('a new meal entry follows the order, whatever the hour', () async {
    final now = DateTime.now();
    // Woke up and had breakfast an hour ago, at whatever time that was.
    final repository = InMemoryMealsRepository(seedDefaultIfEmpty: false);
    final bloc = MealsBloc(
      getRecentMeals: GetRecentMeals(repository),
      saveMeal: SaveMeal(repository),
      deleteMeal: DeleteMeal(repository),
      mealsRepository: repository,
    );
    addTearDown(bloc.close);
    bloc.add(
      MealSaveRequested(
        _meal('Breakfast', now.subtract(const Duration(hours: 1))),
      ),
    );
    await pumpEventQueue();

    bloc.add(MealManualDraftStarted(loggedAt: now));
    await pumpEventQueue();

    expect(bloc.state.draft?.category, 'Lunch');
  });
}
