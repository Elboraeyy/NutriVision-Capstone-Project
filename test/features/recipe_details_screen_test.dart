import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/add_meal_to_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/approve_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/cycle_alternative_meal.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/generate_ai_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/get_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/bloc/meal_plan_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recipe_details.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recommended_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_saved_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/search_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/toggle_save_recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/bloc/recommendations_bloc.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/screens/recipe_details_screen.dart';

// Recipe Details (route `recipe-details`).
// Plan: agents/tests/features/recipe_details.md.

const _lemonId = 'sample-lemon-salmon-couscous';

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(finder);
}

class _Harness {
  _Harness(this.recipes, this.meals);

  final RecommendationsBloc recipes;
  final MealsBloc meals;
}

Future<_Harness> _open(
  WidgetTester tester, {
  String id = _lemonId,
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final recipeRepository = InMemoryRecommendationsRepository();
  final recipes = RecommendationsBloc(
    getRecommendedRecipes: GetRecommendedRecipes(recipeRepository),
    getRecipeDetails: GetRecipeDetails(recipeRepository),
    searchRecipes: SearchRecipes(recipeRepository),
    toggleSaveRecipe: ToggleSaveRecipe(recipeRepository),
    getSavedRecipes: GetSavedRecipes(recipeRepository),
  );
  final planRepository = InMemoryMealPlanRepository(
    recommendationsRepository: InMemoryRecommendationsRepository(),
  );
  final plan = MealPlanBloc(
    getMealPlan: GetMealPlan(planRepository),
    generateAiMealPlan: GenerateAiMealPlan(planRepository),
    cycleAlternativeMeal: CycleAlternativeMeal(planRepository),
    approveMealPlan: ApproveMealPlan(planRepository),
    addMealToPlan: AddMealToPlan(planRepository),
    repository: planRepository,
  );
  final mealsRepository = InMemoryMealsRepository(seedDefaultIfEmpty: false);
  final meals = MealsBloc(
    getRecentMeals: GetRecentMeals(mealsRepository),
    saveMeal: SaveMeal(mealsRepository),
    deleteMeal: DeleteMeal(mealsRepository),
    mealsRepository: mealsRepository,
  );
  addTearDown(() async {
    await recipes.close();
    await plan.close();
    await meals.close();
    planRepository.dispose();
  });
  await tester.runAsync(() async {
    recipes.add(const RecommendationsStarted());
    plan.add(const MealPlanStarted());
    meals.add(const MealsStarted());
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('Discover tab')),
      ),
      GoRoute(
        path: '/details',
        name: 'recipe-details',
        builder: (_, state) =>
            RecipeDetailsScreen(recipeId: state.uri.queryParameters['id']),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: recipes),
        BlocProvider.value(value: plan),
        BlocProvider.value(value: meals),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  router.pushNamed('recipe-details', queryParameters: {'id': id});
  await _flushUi(tester);
  await _flushUi(tester);
  return _Harness(recipes, meals);
}

void main() {
  testWidgets('shows the Figma sections for the recipe', (tester) async {
    await _open(tester);

    expect(find.text('Back'), findsOneWidget);
    expect(find.text('Recipe details'), findsOneWidget);
    expect(find.text('A fresh favorite, step by step.'), findsOneWidget);
    expect(find.text('Lemon salmon & couscous'), findsOneWidget);
    for (final chip in ['25 min total', 'Easy', '30 g protein / serving']) {
      expect(find.text(chip), findsOneWidget, reason: chip);
    }
    expect(find.textContaining('Bright lemon, flaky salmon'), findsOneWidget);
    expect(find.text('What you’ll need'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Salmon fillets, 240 g · 2 × 120 g'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Boiling water, 120 ml'), findsOneWidget);
    expect(find.text('Let’s get cooking'), findsOneWidget);
    expect(find.text('Prep 10 · Cook 15 min'), findsOneWidget);
    for (var step = 1; step <= 4; step++) {
      expect(
        find.bySemanticsLabel(RegExp('^Step $step of 4\\. ')),
        findsOneWidget,
      );
    }
    expect(find.text('Estimated nutrition'), findsOneWidget);
    expect(
      find.text('Per serving · Original recipe, no substitutions'),
      findsOneWidget,
    );
    for (final tile in ['420 kcal', '30 g Protein', '48 g Carbs', '12 g Fat']) {
      expect(find.bySemanticsLabel(tile), findsOneWidget, reason: tile);
    }
    expect(find.textContaining('Not medical advice.'), findsOneWidget);
    expect(find.text('Add to Meal Plan'), findsOneWidget);
    expect(
      find.textContaining('Review serving, date and meal'),
      findsOneWidget,
    );
    // Logging from Recipe Details was removed; planning stays.
    expect(find.text('Log to today’s diary'), findsNothing);
    expect(find.textContaining('diary'), findsNothing);
  });

  testWidgets('the bookmark toggles the saved state without a toast', (
    tester,
  ) async {
    final harness = await _open(tester);

    await tester.tap(find.bySemanticsLabel('Save Lemon salmon & couscous'));
    await _flushUi(tester);

    expect(
      tester.getSemantics(
        find.bySemanticsLabel(
          'Remove Lemon salmon & couscous from saved recipes',
        ),
      ),
      containsSemantics(isToggled: true),
    );
    expect(harness.recipes.state.savedRecipes.single.id, _lemonId);
    expect(find.text('Saved to favorites'), findsNothing);
  });

  testWidgets('"Add to Meal Plan" opens the planning sheet', (tester) async {
    await _open(tester);

    await _tapVisible(tester, find.text('Add to Meal Plan'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Cancel – back to recipe'), findsOneWidget);
  });

  testWidgets('an unknown recipe shows a not-found message', (tester) async {
    await _open(tester, id: 'missing-recipe');

    expect(find.text('Couldn’t find this recipe'), findsOneWidget);
    // The fallback sample recipe is no longer shown in its place.
    expect(find.text('Lemon salmon & couscous'), findsNothing);

    await tester.tap(find.text('Back to Discover'));
    await _flushUi(tester);
    expect(find.text('Discover tab'), findsOneWidget);
  });

  testWidgets('"Back" returns to the previous screen', (tester) async {
    await _open(tester);

    await tester.tap(find.text('Back'));
    await _flushUi(tester);

    expect(find.text('Discover tab'), findsOneWidget);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);

          await tester.scrollUntilVisible(
            find.textContaining('Review serving, date and meal'),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
