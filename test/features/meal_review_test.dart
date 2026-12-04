import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/in_memory_nutrition_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/find_best_food_match.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_primary_pill_button.dart';
import 'package:nutrivision_capstone_project/features/meals/data/models/scanned_meal_mapper.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_screen.dart';

import 'fakes/meal_scan_fakes.dart';

// Edit Entry ("Make it your meal", route `meal-review`). Plan:
// agents/tests/features/meal_review.md.

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Scrolls [finder] to the middle of the viewport, clear of the overlaid
/// header, then taps it.
Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(finder);
}

/// Lets any toast finish so no timers are pending at the end of a test.
Future<void> _dismissToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
}

LoggedMeal _loggedMeal() {
  final now = DateTime.now();
  return LoggedMeal(
    id: 'logged-meal',
    name: 'Chicken & quinoa bowl',
    category: 'Lunch',
    timeLabel: '12:30 PM',
    servingLabel: '1 bowl · Logged at 12:30 PM',
    imageUrl: '',
    nutrition: MealNutrition.fromTotals(
      calories: 520,
      proteinGrams: 40,
      carbsGrams: 54,
      fatGrams: 16,
    ),
    foods: const [
      MealFoodItem(
        name: 'Grilled chicken',
        amount: '100',
        caloriesPer100g: 165,
        proteinPer100g: 31,
        carbsPer100g: 0,
        fatPer100g: 3.6,
      ),
    ],
    loggedAt: DateTime(now.year, now.month, now.day, 12, 30),
  );
}

/// Meals repository that counts save attempts.
class _FlakyMealsRepository extends InMemoryMealsRepository {
  _FlakyMealsRepository({super.initialMeals})
    : super(seedDefaultIfEmpty: false);

  int saveAttempts = 0;

  @override
  Future<void> saveMeal(LoggedMeal meal) async {
    saveAttempts++;
    return super.saveMeal(meal);
  }
}

/// Pumps the review screen with a [MealsBloc] over [repository]. [prepare]
/// sets up the draft before the screen opens.
Future<MealsBloc> _pumpReview(
  WidgetTester tester,
  _FlakyMealsRepository repository, {
  required String mode,
  FutureOr<void> Function(MealsBloc bloc)? prepare,
}) async {
  _setPhoneViewport(tester);
  final bloc = MealsBloc(
    getRecentMeals: GetRecentMeals(repository),
    saveMeal: SaveMeal(repository),
    deleteMeal: DeleteMeal(repository),
    findBestFoodMatch: FindBestFoodMatch(InMemoryNutritionRepository()),
    mealsRepository: repository,
  )..add(const MealsStarted());
  addTearDown(bloc.close);
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await prepare?.call(bloc);
    await Future<void>.delayed(const Duration(milliseconds: 60));
  });
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => MealScreen(mode: mode),
      ),
      GoRoute(
        path: '/home',
        name: 'home',
        builder: (_, _) => const Text('home-screen'),
      ),
      GoRoute(
        path: '/meals/diary',
        name: 'food-diary',
        builder: (_, _) => const SizedBox.shrink(),
      ),
      GoRoute(
        path: '/meals/details',
        name: 'meal-details',
        builder: (_, state) =>
            Text('meal-details:${state.uri.queryParameters['mode']}'),
      ),
      GoRoute(
        path: '/meals/add-food',
        name: 'food-entry',
        builder: (_, state) => const Text('food-entry'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    BlocProvider.value(
      value: bloc,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await _flushUi(tester);
  await _flushUi(tester);
  return bloc;
}

Future<MealsBloc> _pumpScanReview(
  WidgetTester tester,
  _FlakyMealsRepository repository,
) {
  return _pumpReview(
    tester,
    repository,
    mode: 'scan',
    prepare: (bloc) => bloc.add(
      MealScanResultReady(ScannedMealMapper.fromJson(chickenBowlScan())!),
    ),
  );
}

void main() {
  testWidgets('scan review shows the Figma Edit Entry sections', (
    tester,
  ) async {
    await _pumpScanReview(tester, _FlakyMealsRepository());

    expect(find.text('Make it your meal'), findsOneWidget);
    expect(find.text('Review the AI results · Not saved yet'), findsOneWidget);
    expect(find.text('Meal name'), findsOneWidget);
    expect(find.text('Chicken and rice bowl'), findsOneWidget);
    expect(find.text('Foods & portions'), findsOneWidget);
    expect(
      find.text('Correct detected foods and portions before saving.'),
      findsOneWidget,
    );
    expect(find.text('Grilled chicken'), findsOneWidget);
    expect(find.text('White rice'), findsOneWidget);
    expect(
      find.textContaining('Estimated from your photo (confidence: medium)'),
      findsOneWidget,
    );
    expect(find.text('Est. portion · check'), findsNothing);
    expect(find.text('Add a missed food'), findsOneWidget);
    expect(find.text('Estimated nutrition'), findsOneWidget);
    expect(
      find.text('Nutrition values are estimates, not medical advice.'),
      findsOneWidget,
    );
    expect(find.text('Confirm'), findsOneWidget);
    expect(find.text('Confirm & save'), findsNothing);
    expect(
      find.text('Saving adds this meal to your daily totals.'),
      findsOneWidget,
    );
    // The item-count chip is not part of the Figma frame.
    expect(find.text('4 items'), findsNothing);
  });

  testWidgets('food rows expose labelled edit and remove actions', (
    tester,
  ) async {
    final bloc = await _pumpScanReview(tester, _FlakyMealsRepository());
    final handle = tester.ensureSemantics();

    expect(find.bySemanticsLabel('Edit Grilled chicken'), findsOneWidget);
    expect(find.byTooltip('Remove Grilled chicken'), findsOneWidget);
    final foodsBefore = bloc.state.draft!.foods.length;

    await _tapVisible(tester, find.byTooltip('Remove Grilled chicken'));
    await _flushUi(tester);

    expect(bloc.state.draft!.foods, hasLength(foodsBefore - 1));
    expect(find.text('Grilled chicken'), findsNothing);
    handle.dispose();
  });

  testWidgets('Add a missed food adds an ingredient row in place', (
    tester,
  ) async {
    final bloc = await _pumpScanReview(tester, _FlakyMealsRepository());
    final foodsBefore = bloc.state.draft!.foods.length;

    await _tapVisible(tester, find.text('Add a missed food'));
    await _flushUi(tester);
    expect(find.text('Ingredient'), findsOneWidget);
    expect(find.text('Amount (g)'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('missedFoodName')),
      'Olive oil',
    );
    await tester.enterText(
      find.byKey(const ValueKey('missedFoodAmount')),
      '10',
    );
    await tester.tap(find.text('Add'));
    await _flushUi(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    // Same screen, one more food row; no meal route was opened.
    expect(find.text('Make it your meal'), findsOneWidget);
    expect(find.textContaining('food-entry'), findsNothing);
    final foods = bloc.state.draft!.foods;
    expect(foods, hasLength(foodsBefore + 1));
    expect(foods.last.name, 'Olive oil');
    expect(foods.last.amount, '10');
    expect(foods.last.unit, 'g');
    // Known ingredients take their macros from the food database.
    expect(foods.last.caloriesPer100g, 884);
    expect(find.text('Olive oil'), findsOneWidget);
  });

  testWidgets('Add a missed food validates the name and grams', (tester) async {
    final bloc = await _pumpScanReview(tester, _FlakyMealsRepository());
    final foodsBefore = bloc.state.draft!.foods.length;

    await _tapVisible(tester, find.text('Add a missed food'));
    await _flushUi(tester);
    await tester.enterText(find.byKey(const ValueKey('missedFoodAmount')), '0');
    await tester.tap(find.text('Add'));
    await tester.pump();

    expect(find.text('Enter the ingredient name'), findsOneWidget);
    expect(find.text('Enter grams greater than 0'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await _flushUi(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(bloc.state.draft!.foods, hasLength(foodsBefore));
  });

  for (final (label, field) in const [
    ('meal name', 'Meal name, Chicken and rice bowl. Edit'),
    ('food name', 'Edit Grilled chicken'),
  ]) {
    testWidgets('editing the $label then Cancel throws no error and keeps '
        'the name', (tester) async {
      final bloc = await _pumpScanReview(tester, _FlakyMealsRepository());
      final before = bloc.state.draft!;

      await _tapVisible(tester, find.bySemanticsLabel(field));
      await _flushUi(tester);
      await tester.enterText(find.byType(TextField).last, 'Changed name');
      await tester.tap(find.text('Cancel'));
      // Let the dialog's closing animation run to the end.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);
      expect(find.text('Changed name'), findsNothing);
      expect(bloc.state.draft!.name, before.name);
      expect(bloc.state.draft!.foods.first.name, before.foods.first.name);
    });
  }

  testWidgets('renaming a food with Save updates it without an error', (
    tester,
  ) async {
    final bloc = await _pumpScanReview(tester, _FlakyMealsRepository());

    await _tapVisible(tester, find.bySemanticsLabel('Edit Grilled chicken'));
    await _flushUi(tester);
    await tester.enterText(find.byType(TextField).last, 'Chicken thigh');
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _flushUi(tester);

    expect(tester.takeException(), isNull);
    expect(bloc.state.draft!.foods.first.name, 'Chicken thigh');
  });

  testWidgets('edit mode uses the update copy and keeps the meal id', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository(initialMeals: [_loggedMeal()]);
    final bloc = await _pumpReview(
      tester,
      repository,
      mode: 'edit',
      prepare: (bloc) => bloc.add(MealEditDraftStarted(_loggedMeal())),
    );

    expect(find.text('Update your meal'), findsOneWidget);
    expect(
      find.text('Saved meals count toward your daily totals'),
      findsOneWidget,
    );
    expect(find.text('Update meal'), findsOneWidget);

    await _tapVisible(tester, find.text('Update meal'));
    await _flushUi(tester);

    expect(bloc.state.meals, hasLength(1));
    expect(bloc.state.meals.single.id, 'logged-meal');
    expect(find.text('Meal updated in your diary.'), findsOneWidget);
    // Update meal goes to Home (the owner's request), not one step back.
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('home-screen'), findsOneWidget);
    expect(find.byType(MealScreen), findsNothing);
    await _dismissToasts(tester);
  });

  // Owner request, 2026-12-03: "Confirm" saves the scanned meal at once and
  // shows the Meal saved popup (it used to open Meal details first).
  testWidgets('Confirm saves the meal once and shows Meal saved', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository();
    final bloc = await _pumpScanReview(tester, repository);

    await _tapVisible(tester, find.text('Confirm'));
    await _flushUi(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.textContaining('meal-details:'), findsNothing);
    expect(repository.saveAttempts, 1);
    expect(bloc.state.meals, hasLength(1));
    expect(find.text('Meal saved to diary'), findsOneWidget);
  });

  // Owner report, 2026-12-04: behind the Meal saved popup the form emptied
  // ("No foods added yet"); the confirmed meal must stay visible.
  testWidgets('the confirmed meal stays behind the Meal saved popup', (
    tester,
  ) async {
    await _pumpScanReview(tester, _FlakyMealsRepository());

    await _tapVisible(tester, find.text('Confirm'));
    await _flushUi(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Meal saved to diary'), findsOneWidget);
    expect(find.text('No foods added yet'), findsNothing);
    expect(find.text('Grilled chicken'), findsOneWidget);
    expect(find.text('White rice'), findsOneWidget);
    expect(find.text('Saved to your diary'), findsOneWidget);
    expect(find.textContaining('Not saved yet'), findsNothing);
    // The saved meal behind the popup cannot be saved a second time.
    final confirm = tester.widget<AppPrimaryPillButton>(
      find.widgetWithText(AppPrimaryPillButton, 'Confirm'),
    );
    expect(confirm.onPressed, isNull);
  });

  testWidgets('a zero portion blocks the review with a warning', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository();
    await _pumpReview(
      tester,
      repository,
      mode: 'manual',
      prepare: (bloc) async {
        bloc.add(const MealManualDraftStarted());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(
          const MealDraftFoodAdded(
            MealFoodItem(
              name: 'Grilled chicken',
              amount: '0',
              caloriesPer100g: 165,
              proteinPer100g: 31,
              carbsPer100g: 0,
              fatPer100g: 3.6,
            ),
          ),
        );
      },
    );

    await _tapVisible(tester, find.text('Confirm'));
    await tester.pump();

    expect(
      find.text('Enter a portion amount greater than zero.'),
      findsOneWidget,
    );
    expect(find.textContaining('meal-details:'), findsNothing);
    await _dismissToasts(tester);
  });

  testWidgets('an empty draft blocks the review with a warning', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository();
    await _pumpReview(
      tester,
      repository,
      mode: 'manual',
      prepare: (bloc) => bloc.add(const MealManualDraftStarted()),
    );

    expect(find.text('No foods added yet'), findsOneWidget);
    await _tapVisible(tester, find.text('Confirm'));
    await tester.pump();

    expect(find.text('Add at least one food item first.'), findsOneWidget);
    expect(repository.saveAttempts, 0);
    await _dismissToasts(tester);
  });
}
