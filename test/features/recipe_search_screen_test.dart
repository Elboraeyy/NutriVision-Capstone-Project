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
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recipe_details.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_recommended_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/get_saved_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/search_recipes.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/usecases/toggle_save_recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/bloc/recommendations_bloc.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/screens/recipe_search_screen.dart';

import 'fakes/meal_plan_fixtures.dart';

// Recipe Search & Filters (route `recipe-search`).
// Plan: agents/tests/features/recipe_search.md.

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Lets toasts and scroll animations finish so no timers stay pending.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(finder);
}

/// Recommendations repository that can fail on load.
class _RecipesRepository extends InMemoryRecommendationsRepository {
  _RecipesRepository({this.fail = false});

  bool fail;

  @override
  Future<List<Recipe>> getRecommendedRecipes() async {
    if (fail) throw Exception('recipes unavailable');
    return super.getRecommendedRecipes();
  }
}

class _Harness {
  _Harness(this.bloc, this.repository, this.planBloc);

  final RecommendationsBloc bloc;
  final _RecipesRepository repository;
  final MealPlanBloc? planBloc;
}

Future<_Harness> _open(
  WidgetTester tester, {
  bool fail = false,
  Size size = const Size(390, 844),
  double textScale = 1.0,
  Map<String, String> query = const {},
  bool withMealPlan = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final repository = _RecipesRepository(fail: fail);
  final bloc = RecommendationsBloc(
    getRecommendedRecipes: GetRecommendedRecipes(repository),
    getRecipeDetails: GetRecipeDetails(repository),
    searchRecipes: SearchRecipes(repository),
    toggleSaveRecipe: ToggleSaveRecipe(repository),
    getSavedRecipes: GetSavedRecipes(repository),
  );
  addTearDown(bloc.close);

  MealPlanBloc? planBloc;
  InMemoryMealPlanRepository? plannedRepository;
  if (withMealPlan) {
    final planRepository = plannedRepository = InMemoryMealPlanRepository(
      recommendationsRepository: InMemoryRecommendationsRepository(),
    );
    planBloc = MealPlanBloc(
      getMealPlan: GetMealPlan(planRepository),
      generateAiMealPlan: GenerateAiMealPlan(planRepository),
      cycleAlternativeMeal: CycleAlternativeMeal(planRepository),
      approveMealPlan: ApproveMealPlan(planRepository),
      addMealToPlan: AddMealToPlan(planRepository),
      repository: planRepository,
    );
    addTearDown(() async {
      await planBloc!.close();
      planRepository.dispose();
    });
  }

  await tester.runAsync(() async {
    bloc.add(const RecommendationsStarted());
    // Replacing needs a plan the user made; a day nobody planned is empty.
    final plans = plannedRepository;
    if (plans != null) await approveCatalogDay(plans, DateTime.now());
    planBloc?.add(const MealPlanStarted());
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        name: 'home',
        builder: (_, _) => const Scaffold(body: Text('Previous screen')),
      ),
      GoRoute(
        path: '/search',
        name: 'recipe-search',
        builder: (_, state) => RecipeSearchScreen(
          replaceMealId: state.uri.queryParameters['replaceMealId'],
          isDraftPlan: state.uri.queryParameters['isDraft'] == 'true',
        ),
      ),
      for (final name in ['saved-recipes', 'recipe-details'])
        GoRoute(
          path: '/stub/$name',
          name: name,
          builder: (_, state) =>
              Text('route:$name:${state.uri.queryParameters['id'] ?? ''}'),
        ),
    ],
  );
  addTearDown(router.dispose);

  final app = MaterialApp.router(
    theme: AppTheme.light,
    routerConfig: router,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
  );
  await tester.pumpWidget(
    planBloc == null
        ? BlocProvider.value(value: bloc, child: app)
        : MultiBlocProvider(
            providers: [
              BlocProvider.value(value: bloc),
              BlocProvider.value(value: planBloc),
            ],
            child: app,
          ),
  );
  router.pushNamed('recipe-search', queryParameters: query);
  await _flushUi(tester);
  return _Harness(bloc, repository, planBloc);
}

String _matchesLabel(int count) =>
    '$count ${count == 1 ? 'recipe matches' : 'recipes match'}';

String _showLabel(int count) =>
    'Show $count ${count == 1 ? 'recipe' : 'recipes'}';

void main() {
  testWidgets('shows the Figma sections with every recipe by default', (
    tester,
  ) async {
    final harness = await _open(tester);
    final count = harness.bloc.state.filteredRecipes.length;

    expect(find.text('NutriVision'), findsOneWidget);
    expect(find.text('Back'), findsNothing);
    expect(find.text('Saved recipes'), findsOneWidget);
    expect(find.text('Find your next meal.'), findsOneWidget);
    expect(
      find.text('A few ingredients. Plenty of possibilities.'),
      findsOneWidget,
    );
    expect(find.text('Search by recipe or ingredient'), findsOneWidget);
    expect(find.byTooltip('Search filters'), findsOneWidget);
    expect(find.text('Refine your recipes'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
    expect(find.text('Ingredients you have'), findsOneWidget);
    expect(find.text('Add an ingredient'), findsOneWidget);
    for (final item in ['Oats', 'Berries', 'Salmon']) {
      expect(find.text(item), findsOneWidget, reason: item);
    }
    expect(find.text('Example ingredients · Edit anytime'), findsOneWidget);
    expect(find.text('Calories'), findsOneWidget);
    expect(find.text('Up to 800 kcal'), findsOneWidget);
    expect(find.text('100 kcal'), findsOneWidget);
    expect(find.text('800 kcal'), findsOneWidget);
    expect(find.text('Protein'), findsOneWidget);
    expect(find.text('At least 0 g'), findsOneWidget);
    expect(find.text('0 g'), findsOneWidget);
    expect(find.text('50 g+'), findsOneWidget);
    expect(count, greaterThan(1));
    expect(find.text(_showLabel(count)), findsOneWidget);
    expect(find.text(_matchesLabel(count)), findsOneWidget);
  });

  testWidgets('search and ingredients narrow the results', (tester) async {
    final harness = await _open(tester);

    await tester.enterText(find.byType(TextField).first, 'Salmon');
    await _flushUi(tester);
    expect(harness.bloc.state.searchQuery, 'Salmon');
    expect(find.text('Lemon salmon & couscous'), findsOneWidget);
    expect(find.text(_matchesLabel(1)), findsOneWidget);
    expect(find.text(_showLabel(1)), findsOneWidget);
    expect(find.text('Chicken & quinoa bowl'), findsNothing);
  });

  testWidgets('suggestions and typed ingredients become selected chips', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _tapVisible(tester, find.text('Salmon'));
    await _flushUi(tester);
    expect(harness.bloc.state.selectedIngredients, ['Salmon']);
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp(r'^Salmon, selected'))),
      containsSemantics(isSelected: true, isButton: true),
    );
    // Suggestions hide once something is selected.
    expect(find.text('Oats'), findsNothing);
    expect(
      find.text('Your ingredients · Tap one to remove it'),
      findsOneWidget,
    );

    final ingredientField = find.byType(TextField).at(1);
    await tester.enterText(ingredientField, 'Couscous');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _flushUi(tester);
    expect(harness.bloc.state.selectedIngredients, ['Salmon', 'Couscous']);

    // A duplicate in another case is ignored.
    await tester.enterText(ingredientField, 'salmon');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _flushUi(tester);
    expect(harness.bloc.state.selectedIngredients, ['Salmon', 'Couscous']);

    await _tapVisible(tester, find.text('Couscous'));
    await _flushUi(tester);
    expect(harness.bloc.state.selectedIngredients, ['Salmon']);
  });

  testWidgets('sliders change the calorie and protein filters', (tester) async {
    final harness = await _open(tester);

    final calories = find.byType(Slider).first;
    await tester.runAsync(
      () => Scrollable.ensureVisible(tester.element(calories), alignment: .5),
    );
    await tester.pump();
    await tester.drag(calories, const Offset(-150, 0));
    await _flushUi(tester);
    final maxCalories = harness.bloc.state.maxCalories;
    expect(maxCalories, lessThan(800));
    expect(find.text('Up to $maxCalories kcal'), findsOneWidget);
    expect(
      harness.bloc.state.filteredRecipes.every(
        (r) => r.calories <= maxCalories,
      ),
      isTrue,
    );

    final protein = find.byType(Slider).last;
    await tester.runAsync(
      () => Scrollable.ensureVisible(tester.element(protein), alignment: .5),
    );
    await tester.pump();
    await tester.drag(protein, const Offset(120, 0));
    await _flushUi(tester);
    final minProtein = harness.bloc.state.minProtein;
    expect(minProtein, greaterThan(0));
    expect(find.text('At least $minProtein g'), findsOneWidget);

    // Sliders announce their value.
    expect(
      tester.getSemantics(protein),
      containsSemantics(value: 'At least $minProtein g'),
    );
  });

  testWidgets('reset clears search, ingredients and sliders without a toast', (
    tester,
  ) async {
    final harness = await _open(tester);
    await tester.enterText(find.byType(TextField).first, 'Salmon');
    await _flushUi(tester);
    await _tapVisible(tester, find.text('Oats'));
    await _flushUi(tester);
    harness.bloc.add(const RecipeCaloriesFilterChanged(400));
    await _flushUi(tester);

    await _tapVisible(tester, find.text('Reset'));
    await _flushUi(tester);

    final state = harness.bloc.state;
    expect(state.searchQuery, isEmpty);
    expect(state.selectedIngredients, isEmpty);
    expect(state.maxCalories, 800);
    expect(state.minProtein, 0);
    expect(find.text('Salmon'), findsOneWidget); // suggestion chip only
    expect(find.text('Filters reset'), findsNothing);
  });

  testWidgets('"Show N recipes" scrolls to the results without a toast', (
    tester,
  ) async {
    final harness = await _open(tester);
    final count = harness.bloc.state.filteredRecipes.length;
    final heading = find.text(_matchesLabel(count));
    final before = tester.getTopLeft(heading).dy;

    await _tapVisible(tester, find.text(_showLabel(count)));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(heading).dy, lessThan(before));
    expect(tester.getTopLeft(heading).dy, lessThan(844));
    expect(find.textContaining('matching recipes'), findsNothing);
  });

  testWidgets('the filter icon hides and shows the refine card', (
    tester,
  ) async {
    await _open(tester);

    await tester.tap(find.byTooltip('Search filters'));
    await tester.pump();
    expect(find.text('Refine your recipes'), findsNothing);

    await tester.tap(find.byTooltip('Search filters'));
    await tester.pump();
    expect(find.text('Refine your recipes'), findsOneWidget);
  });

  testWidgets('no matches offers "Reset filters", which recovers', (
    tester,
  ) async {
    final harness = await _open(tester);
    await tester.enterText(find.byType(TextField).first, 'zzzz');
    await _flushUi(tester);

    expect(find.text(_matchesLabel(0)), findsOneWidget);
    expect(find.text('No recipes match these filters'), findsOneWidget);
    await _tapVisible(tester, find.text('Reset filters'));
    await _flushUi(tester);

    expect(harness.bloc.state.searchQuery, isEmpty);
    expect(find.text('No recipes match these filters'), findsNothing);
  });

  testWidgets('a failed load shows "Try again", which recovers', (
    tester,
  ) async {
    final harness = await _open(tester, fail: true);

    expect(find.text('Couldn’t load recipes'), findsOneWidget);
    harness.repository.fail = false;
    await _tapVisible(tester, find.text('Try again'));
    await _flushUi(tester);
    await _flushUi(tester);

    expect(find.text('Couldn’t load recipes'), findsNothing);
    expect(find.text('Lemon salmon & couscous'), findsOneWidget);
  });

  testWidgets('cards open details, bookmarks toggle silently, header links', (
    tester,
  ) async {
    final harness = await _open(tester);
    final recipe = harness.bloc.state.filteredRecipes.first;

    final bookmark = find.bySemanticsLabel('Save ${recipe.title}');
    await _tapVisible(tester, bookmark);
    await _flushUi(tester);
    expect(
      find.bySemanticsLabel('Remove ${recipe.title} from saved recipes'),
      findsOneWidget,
    );
    expect(find.text('Saved to favorites'), findsNothing);

    await _tapVisible(tester, find.text(recipe.title));
    await _flushUi(tester);
    expect(find.text('route:recipe-details:${recipe.id}'), findsOneWidget);
  });

  testWidgets('"Saved recipes" opens the saved list', (tester) async {
    await _open(tester);

    await tester.tap(find.text('Saved recipes'));
    await _flushUi(tester);

    expect(find.text('route:saved-recipes:'), findsOneWidget);
  });

  testWidgets('replace mode swaps the planned meal and returns', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    // Load the plan first so the meal id to replace is known.
    final probe = await _open(tester, withMealPlan: true);
    final mealId = probe.planBloc!.state.activePlan!.meals.first.id;
    final router = GoRouter.of(tester.element(find.byType(RecipeSearchScreen)));
    router.pop();
    await _flushUi(tester);
    router.pushNamed(
      'recipe-search',
      queryParameters: {'replaceMealId': mealId, 'isDraft': 'false'},
    );
    await _flushUi(tester);

    expect(find.text('Choose a replacement.'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
    expect(find.textContaining('Use for plan'), findsWidgets);

    final recipe = probe.bloc.state.filteredRecipes.first;
    await _tapVisible(
      tester,
      find.bySemanticsLabel('Use ${recipe.title} for your plan'),
    );
    await _flushUi(tester);

    expect(find.text('Previous screen'), findsOneWidget);
    expect(find.textContaining('Selected "${recipe.title}"'), findsOneWidget);
    final replaced = probe.planBloc!.state.activePlan!.meals.firstWhere(
      (m) => m.id == mealId,
    );
    expect(replaced.title, recipe.title);
    await _settleToasts(tester);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);

          await _tapVisible(tester, find.text('Salmon'));
          await _flushUi(tester);
          expect(tester.takeException(), isNull);
        });
      }
    }
    testWidgets('replace mode 320×568 @ 1.3', (tester) async {
      await _open(
        tester,
        size: const Size(320, 568),
        textScale: 1.3,
        query: const {'replaceMealId': 'm1_alt1'},
      );
      expect(tester.takeException(), isNull);
    });
  });
}
