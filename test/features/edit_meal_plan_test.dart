import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/planned_meal.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/add_meal_to_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/approve_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/cycle_alternative_meal.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/generate_ai_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/get_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/bloc/meal_plan_bloc.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/edit_meal_plan_screen.dart';

import 'fakes/meal_plan_fixtures.dart';

// Edit Meal Plan (route `edit-meal-plan`). Plan:
// agents/tests/features/edit_meal_plan.md.

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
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

Future<void> _dismissToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
}

/// Meal plan repository whose next [failuresLeft] regenerations throw, and
/// whose regenerations wait for [gate] when it is set.
class _MealPlanRepository extends InMemoryMealPlanRepository {
  _MealPlanRepository()
    : super(recommendationsRepository: InMemoryRecommendationsRepository());

  int failuresLeft = 0;
  Completer<void>? gate;

  @override
  Future<PlannedMeal> cycleAlternativeMeal(
    String mealId, {
    bool includeAiRecipes = false,
    String? currentTitle,
  }) async {
    final pending = gate;
    if (pending != null) await pending.future;
    if (failuresLeft > 0) {
      failuresLeft--;
      throw Exception('generator unavailable');
    }
    return super.cycleAlternativeMeal(
      mealId,
      includeAiRecipes: includeAiRecipes,
      currentTitle: currentTitle,
    );
  }
}

Future<MealPlanBloc> _openEditPlan(
  WidgetTester tester, {
  _MealPlanRepository? repository,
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

  final planRepository = repository ?? _MealPlanRepository();
  final bloc = MealPlanBloc(
    getMealPlan: GetMealPlan(planRepository),
    generateAiMealPlan: GenerateAiMealPlan(planRepository),
    cycleAlternativeMeal: CycleAlternativeMeal(planRepository),
    approveMealPlan: ApproveMealPlan(planRepository),
    addMealToPlan: AddMealToPlan(planRepository),
    repository: planRepository,
  );
  addTearDown(() async {
    await bloc.close();
    planRepository.dispose();
  });
  await tester.runAsync(() async {
    // Editing needs a plan the user made; a day nobody planned is empty.
    await approveCatalogDay(planRepository, DateTime.now());
    bloc.add(const MealPlanStarted());
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });

  final router = GoRouter(
    initialLocation: '/meal-plan',
    routes: [
      GoRoute(
        path: '/meal-plan',
        builder: (_, _) => const Text('meal-plan-route'),
        routes: [
          GoRoute(
            path: 'edit',
            name: 'edit-meal-plan',
            builder: (_, _) => const EditMealPlanScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/recipe',
        name: 'recipe-details',
        builder: (context, state) => Column(
          children: [
            Text('recipe:${state.uri.queryParameters['id']}'),
            TextButton(
              onPressed: () => GoRouter.of(context).pop(),
              child: const Text('Close recipe'),
            ),
          ],
        ),
      ),
      GoRoute(
        path: '/recipe-search',
        name: 'recipe-search',
        builder: (_, state) => Text(
          'replace:${state.uri.queryParameters['replaceMealId']}:'
          '${state.uri.queryParameters['isDraft']}',
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    BlocProvider.value(
      value: bloc,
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
  await _flushUi(tester);
  router.pushNamed('edit-meal-plan');
  await _flushUi(tester);
  return bloc;
}

final _generate = find.widgetWithText(OutlinedButton, 'Generate new meal');

List<bool> _generateEnabled(WidgetTester tester) => tester
    .widgetList<OutlinedButton>(_generate)
    .map((b) => b.onPressed != null)
    .toList();

void main() {
  testWidgets('shows the Figma sections and no separate save action', (
    tester,
  ) async {
    final bloc = await _openEditPlan(tester);
    final plan = bloc.state.activePlan!;

    expect(find.text('Back'), findsOneWidget);
    expect(find.text('A good day ahead.'), findsOneWidget);
    expect(
      find.text(
        '${DateFormat('EEEE, MMM d, y').format(plan.date)} · Daily Meal Plan',
      ),
      findsOneWidget,
    );
    expect(find.text('Planned nutrition'), findsOneWidget);
    expect(find.text('On your menu'), findsOneWidget);

    final breakfast = plan.meals.first;
    expect(find.text(breakfast.title), findsOneWidget);
    expect(find.text('Est. ${breakfast.calories} kcal'), findsWidgets);
    expect(
      find.text(
        '${breakfast.proteinGrams} g protein · ${breakfast.carbsGrams} g '
        'carbs · ${breakfast.fatGrams} g fat',
      ),
      findsOneWidget,
    );
    expect(find.textContaining(RegExp(r'^Allergens: ')), findsWidgets);
    expect(find.textContaining('No declared allergens'), findsNothing);
    expect(_generate, findsNWidgets(plan.meals.length));
    expect(
      find.text('Replace meal from Discover'),
      findsNWidgets(plan.meals.length),
    );
    expect(find.textContaining('Changes save as you make them'), findsOne);
    expect(find.text('Save plan changes'), findsNothing);
    expect(find.text('Tap swap to cycle'), findsNothing);
  });

  testWidgets(
    'Generate new meal shows progress, blocks other regenerations, then swaps',
    (tester) async {
      final repository = _MealPlanRepository()..gate = Completer<void>();
      final bloc = await _openEditPlan(tester, repository: repository);
      final breakfast = bloc.state.activePlan!.meals.first;

      await _tapVisible(
        tester,
        find.bySemanticsLabel(
          'Generate a new meal instead of ${breakfast.title}',
        ),
      );
      await tester.pump();

      expect(find.text('Generating…'), findsOneWidget);
      expect(_generateEnabled(tester), everyElement(isFalse));

      repository.gate!.complete();
      await _flushUi(tester);

      expect(find.text('Generating…'), findsNothing);
      expect(_generateEnabled(tester), everyElement(isTrue));
      final swapped = bloc.state.activePlan!.meals.first;
      expect(find.text('Swapped ${swapped.title}'), findsOneWidget);
      await _dismissToasts(tester);
    },
  );

  testWidgets('a failed regeneration shows an error and re-enables actions', (
    tester,
  ) async {
    final repository = _MealPlanRepository()..failuresLeft = 1;
    final bloc = await _openEditPlan(tester, repository: repository);
    final before = bloc.state.activePlan!.meals.first;

    await _tapVisible(
      tester,
      find.bySemanticsLabel('Generate a new meal instead of ${before.title}'),
    );
    await _flushUi(tester);

    expect(find.text('Couldn’t generate a new meal. Try again.'), findsOne);
    expect(bloc.state.activePlan!.meals.first.title, before.title);
    expect(_generateEnabled(tester), everyElement(isTrue));
    await _dismissToasts(tester);
  });

  testWidgets('Replace meal from Discover opens recipe search for that meal', (
    tester,
  ) async {
    final bloc = await _openEditPlan(tester);
    final breakfast = bloc.state.activePlan!.meals.first;

    await _tapVisible(
      tester,
      find.bySemanticsLabel(
        'Replace ${breakfast.title} with a Discover recipe',
      ),
    );
    await _flushUi(tester);

    expect(find.text('replace:${breakfast.id}:false'), findsOneWidget);
  });

  testWidgets('tapping a meal opens its Recipe Details and returns to Edit', (
    tester,
  ) async {
    final bloc = await _openEditPlan(tester);
    final meals = bloc.state.activePlan!.meals;
    final withRecipe = meals.firstWhere((m) => m.recipeId != null);

    await _tapVisible(tester, find.text(withRecipe.title));
    await _flushUi(tester);
    expect(find.text('recipe:${withRecipe.recipeId}'), findsOneWidget);
    expect(find.text('meal-plan-route'), findsNothing);

    await tester.tap(find.text('Close recipe'));
    await _flushUi(tester);
    // Back on Edit Plan with the same meals.
    expect(find.byType(EditMealPlanScreen), findsOneWidget);
    expect(bloc.state.activePlan!.meals, meals);
  });

  testWidgets('a meal without a recipe is not tappable', (tester) async {
    final bloc = await _openEditPlan(tester);
    final meals = bloc.state.activePlan!.meals;
    final noRecipe = meals.where((m) => m.recipeId == null).toList();
    if (noRecipe.isEmpty) return;

    await _tapVisible(tester, find.text(noRecipe.first.title));
    await _flushUi(tester);
    expect(find.byType(EditMealPlanScreen), findsOneWidget);
    expect(find.textContaining('recipe:'), findsNothing);
  });

  testWidgets('Back returns to the meal plan', (tester) async {
    await _openEditPlan(tester);

    await tester.tap(find.text('Back'));
    await _flushUi(tester);

    expect(find.text('meal-plan-route'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    await _openEditPlan(tester, size: const Size(320, 568), textScale: 1.3);

    expect(tester.takeException(), isNull);
    await tester.runAsync(
      () => Scrollable.ensureVisible(
        tester.element(find.textContaining('Changes save as you make them')),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
