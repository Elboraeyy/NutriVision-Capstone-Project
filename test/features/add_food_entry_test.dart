import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/add_food_entry_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/food_search_results_screen.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/in_memory_nutrition_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/get_favorite_foods.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/search_foods.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/toggle_favorite_food.dart';
import 'package:nutrivision_capstone_project/features/nutrition/presentation/bloc/food_catalog_bloc.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/ai_food_estimate_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/entities/food_estimate_exception.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/estimate_food_nutrition.dart';
import 'package:nutrivision_capstone_project/features/nutrition/presentation/cubit/food_check_cubit.dart';

import 'fakes/favorite_foods_remote_fake.dart';
import 'fakes/food_estimate_fakes.dart';

// Add Manually ("Your food entry", route `food-entry`). Plan:
// agents/tests/features/add_food_entry.md.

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

/// Lets a route push or pop transition finish.
Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _dismissToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
}

/// Meals repository that counts save attempts.
class _FlakyMealsRepository extends InMemoryMealsRepository {
  _FlakyMealsRepository() : super(seedDefaultIfEmpty: false);

  int saveAttempts = 0;

  /// The next save throws when true.
  bool failNextSave = false;

  /// When set, saves wait for it, keeping a save "in flight".
  Completer<void>? gate;

  @override
  Future<void> saveMeal(LoggedMeal meal) async {
    saveAttempts++;
    final pending = gate;
    if (pending != null) await pending.future;
    if (failNextSave) {
      failNextSave = false;
      throw Exception('storage unavailable');
    }
    return super.saveMeal(meal);
  }
}

String _todayIso() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
}

/// Opens the food entry screen on top of a stub root route, with a
/// [MealsBloc] over [repository], and searches for [query].
Future<MealsBloc> _openFoodEntry(
  WidgetTester tester,
  _FlakyMealsRepository repository, {
  String query = 'Grilled',
  NutritionRepository? nutrition,
  FakeFoodEstimateRemote? foodRemote,
}) async {
  _setPhoneViewport(tester);
  final nutritionRepository = nutrition ?? InMemoryNutritionRepository();
  final catalog = FoodCatalogBloc(
    searchFoods: SearchFoods(nutritionRepository),
    getFavoriteFoods: GetFavoriteFoods(nutritionRepository),
    toggleFavoriteFood: ToggleFavoriteFood(nutritionRepository),
    repository: nutritionRepository,
  );
  addTearDown(catalog.close);
  final bloc = MealsBloc(
    getRecentMeals: GetRecentMeals(repository),
    saveMeal: SaveMeal(repository),
    deleteMeal: DeleteMeal(repository),
    mealsRepository: repository,
  )..add(const MealsStarted());
  addTearDown(bloc.close);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Text('root-route')),
      GoRoute(
        path: '/home',
        name: 'home',
        builder: (_, _) => const Text('home-route'),
      ),
      GoRoute(
        path: '/meals/diary',
        name: 'food-diary',
        builder: (_, _) => const Text('diary-route'),
      ),
      GoRoute(
        path: '/meals/add-food',
        name: 'food-entry',
        builder: (_, state) => AddFoodEntryScreen(
          initialCategory: state.uri.queryParameters['category'],
          dateIso: state.uri.queryParameters['date'],
        ),
      ),
      GoRoute(
        path: '/meals/review',
        name: 'meal-review',
        builder: (_, state) =>
            Text('review-route mode=${state.uri.queryParameters['mode']}'),
      ),
      GoRoute(
        path: '/meals/add-food/results',
        name: 'food-search-results',
        builder: (_, state) => FoodSearchResultsScreen(
          args: state.extra is FoodSearchResultsArgs
              ? state.extra! as FoodSearchResultsArgs
              : null,
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: bloc),
        BlocProvider.value(value: catalog),
        if (foodRemote != null)
          BlocProvider(
            create: (_) => FoodCheckCubit(
              estimateFoodNutrition: EstimateFoodNutrition(
                AiFoodEstimateRepository(remote: foodRemote),
              ),
            ),
          ),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await _flushUi(tester);
  router.pushNamed(
    'food-entry',
    queryParameters: {'category': 'Lunch', 'date': _todayIso()},
  );
  await _flushUi(tester);
  if (query.isNotEmpty) {
    await tester.enterText(find.byType(TextField).first, query);
    await _flushUi(tester);
  }
  return bloc;
}

void main() {
  testWidgets('log mode shows the Figma sections with per-100 g estimates', (
    tester,
  ) async {
    await _openFoodEntry(tester, _FlakyMealsRepository());

    expect(find.text('Your food entry'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Add or edit food · Not saved yet'), findsOneWidget);
    expect(find.text('Find your food'), findsOneWidget);
    expect(find.text('Meals'), findsOneWidget);
    expect(find.text('Favorites'), findsOneWidget);
    expect(find.text('Food database · Estimates per 100 g'), findsOneWidget);
    expect(find.text('Grilled chicken'), findsOneWidget);
    expect(find.text('Protein · 165 kcal · 31 g protein'), findsOneWidget);
    expect(find.text('Portion for Grilled chicken'), findsOneWidget);
    expect(find.text('198 kcal'), findsOneWidget);
    expect(find.text('Meal'), findsOneWidget);
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Time eaten'), findsOneWidget);
    expect(find.text('Edit entry'), findsOneWidget);
    expect(
      find.text('Saved entries update Diary, Home and Progress.'),
      findsOneWidget,
    );
  });

  testWidgets('dropdown values keep the app font', (tester) async {
    await _openFoodEntry(tester, _FlakyMealsRepository());

    final style = DefaultTextStyle.of(tester.element(find.text('Lunch'))).style;
    expect(style.fontFamily, 'PlusJakartaSans');
  });

  testWidgets('selecting another result updates the portion card', (
    tester,
  ) async {
    await _openFoodEntry(tester, _FlakyMealsRepository());

    await _tapVisible(tester, find.text('Grilled shrimp'));
    await _flushUi(tester);

    expect(find.text('Portion for Grilled shrimp'), findsOneWidget);
    expect(find.text('Portion for Grilled chicken'), findsNothing);
  });

  testWidgets('a favorite shows under Favorites and can be removed', (
    tester,
  ) async {
    await _openFoodEntry(tester, _FlakyMealsRepository());

    await _tapVisible(
      tester,
      find.byTooltip('Add Grilled chicken to favorites'),
    );
    await _flushUi(tester);
    expect(
      find.byTooltip('Remove Grilled chicken from favorites'),
      findsOneWidget,
    );

    await _tapVisible(tester, find.text('Favorites'));
    await _flushUi(tester);
    expect(find.text('Grilled chicken'), findsOneWidget);
    expect(find.text('Grilled shrimp'), findsNothing);
    // "Create custom food" belongs to Meals, not Favorites.
    expect(find.text('Create custom food'), findsNothing);
    expect(
      find.text('Your starred foods · Estimates per 100 g'),
      findsOneWidget,
    );

    await _tapVisible(
      tester,
      find.byTooltip('Remove Grilled chicken from favorites'),
    );
    await _flushUi(tester);
    expect(find.text('No favorite foods yet'), findsOneWidget);
    expect(find.text('Create custom food'), findsNothing);
  });

  testWidgets('Create custom food appears in Meals, also for no matches', (
    tester,
  ) async {
    await _openFoodEntry(tester, _FlakyMealsRepository());
    expect(find.text('Create custom food'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'zzzz no food');
    await _flushUi(tester);
    expect(find.text('No matching foods in catalog'), findsOneWidget);
    expect(find.text('Create custom food'), findsOneWidget);
  });

  testWidgets('a custom food needs a name and valid values', (tester) async {
    await _openFoodEntry(tester, _FlakyMealsRepository(), query: '');

    await _tapVisible(tester, find.text('Create custom food'));
    await tester.pumpAndSettle();
    expect(find.text('Values per 100 g'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'kcal'), '-5');
    await tester.tap(find.text('Use food'));
    await tester.pump();
    expect(find.text('Enter a food name'), findsOneWidget);
    expect(
      find.text('Enter numbers of 0 or more for every value.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Food name'),
      'Homemade granola',
    );
    await tester.enterText(find.widgetWithText(TextField, 'kcal'), '450');
    await tester.tap(find.text('Use food'));
    await tester.pumpAndSettle();
    expect(find.text('Portion for Homemade granola'), findsOneWidget);
  });

  testWidgets('Edit entry starts a meal draft and opens Make it your meal '
      'without saving', (tester) async {
    final repository = _FlakyMealsRepository();
    final bloc = await _openFoodEntry(tester, repository);

    await _tapVisible(tester, find.text('Edit entry'));
    await _flushUi(tester);

    expect(find.text('review-route mode=manual'), findsOneWidget);
    final draft = bloc.state.draft!;
    expect(draft.source, 'manual');
    expect(draft.name, 'Grilled chicken');
    expect(draft.category, 'Lunch');
    expect(draft.foods, hasLength(1));
    expect(draft.foods.single.name, 'Grilled chicken');
    expect(draft.foods.single.amount, '120');
    // Nothing is in the diary until Meal details "Confirm & save".
    expect(repository.saveAttempts, 0);
    expect(bloc.state.meals, isEmpty);
  });

  // Owner request, 2026-12-03: Confirm saves the food straight to the diary,
  // next to Edit entry.
  // Audit improvement, 2026-12-03: log a meal eaten before with one tap.
  group('Eaten before', () {
    LoggedMeal pastMeal(String id, String name, DateTime at) => LoggedMeal(
      id: id,
      name: name,
      category: 'Lunch',
      timeLabel: 'Yesterday',
      servingLabel: '1 bowl',
      imageUrl: '',
      nutrition: MealNutrition.fromTotals(
        calories: 520,
        proteinGrams: 40,
        carbsGrams: 50,
        fatGrams: 14,
      ),
      foods: const [MealFoodItem(name: 'Chicken', amount: '150')],
      loggedAt: at,
    );

    test('logging again saves a copy at the new meal and time', () async {
      final repository = _FlakyMealsRepository();
      final bloc = MealsBloc(
        getRecentMeals: GetRecentMeals(repository),
        saveMeal: SaveMeal(repository),
        deleteMeal: DeleteMeal(repository),
        mealsRepository: repository,
      );
      addTearDown(bloc.close);
      final original = pastMeal(
        'old',
        'Chicken bowl',
        DateTime(2026, 12, 2, 13),
      );
      await repository.saveMeal(original);
      final at = DateTime(2026, 12, 3, 20, 15);

      bloc.add(
        MealLogAgainRequested(original, category: 'Dinner', loggedAt: at),
      );
      final saved = await bloc.stream.firstWhere((s) => s.saveCounter == 1);

      expect(saved.meals, hasLength(2));
      final copy = saved.lastSavedMeal!;
      expect(copy.id, isNot('old'));
      expect(copy.name, 'Chicken bowl');
      expect(copy.category, 'Dinner');
      expect(copy.loggedAt, at);
      expect(copy.nutrition.calories, 520);
      expect(copy.foods.single.name, 'Chicken');
      expect(saved.meals.any((m) => m.id == 'old'), isTrue);
    });

    testWidgets('lists each meal once, newest first, and logs it again', (
      tester,
    ) async {
      final repository = _FlakyMealsRepository();
      final now = DateTime.now();
      await repository.saveMeal(
        pastMeal('a', 'Chicken bowl', now.subtract(const Duration(days: 3))),
      );
      await repository.saveMeal(
        pastMeal('b', 'Lentil soup', now.subtract(const Duration(days: 2))),
      );
      await repository.saveMeal(
        pastMeal('c', 'Chicken bowl', now.subtract(const Duration(days: 1))),
      );
      final bloc = await _openFoodEntry(tester, repository, query: '');

      await _tapVisible(tester, find.text('Eaten before'));
      await _flushUi(tester);

      expect(find.text('Chicken bowl'), findsOneWidget);
      expect(find.text('Lentil soup'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Chicken bowl')).dy,
        lessThan(tester.getTopLeft(find.text('Lentil soup')).dy),
      );

      await _tapVisible(tester, find.bySemanticsLabel('Log Lentil soup again'));
      await _flushUi(tester);
      await _settleRoute(tester);

      expect(bloc.state.meals, hasLength(4));
      expect(bloc.state.lastSavedMeal?.name, 'Lentil soup');
      expect(bloc.state.lastSavedMeal?.category, 'Lunch');
      expect(find.text('Meal saved to diary'), findsOneWidget);
    });

    testWidgets('without past meals it explains what will show', (
      tester,
    ) async {
      await _openFoodEntry(tester, _FlakyMealsRepository(), query: '');

      await _tapVisible(tester, find.text('Eaten before'));
      await _flushUi(tester);

      expect(
        find.text('Meals you log show here, so you can log them again.'),
        findsOneWidget,
      );
    });
  });

  group('Confirm', () {
    testWidgets('saves the selected food once and shows Meal saved', (
      tester,
    ) async {
      final repository = _FlakyMealsRepository();
      final bloc = await _openFoodEntry(tester, repository);
      final gate = repository.gate = Completer<void>();

      await _tapVisible(tester, find.text('Confirm'));
      await tester.pump();
      // A second tap while saving does not log the food twice.
      await tester.tap(find.text('Confirm'), warnIfMissed: false);
      await tester.pump();
      gate.complete();
      repository.gate = null;
      await _flushUi(tester);
      await _settleRoute(tester);

      expect(repository.saveAttempts, 1);
      final saved = bloc.state.meals.single;
      expect(saved.name, 'Grilled chicken');
      expect(saved.category, 'Lunch');
      expect(saved.foods.single.amount, '120');
      expect(find.text('Meal saved to diary'), findsOneWidget);
      expect(find.textContaining('review-route'), findsNothing);
    });

    testWidgets('a failed save stays here with an error and can retry', (
      tester,
    ) async {
      final repository = _FlakyMealsRepository()..failNextSave = true;
      final bloc = await _openFoodEntry(tester, repository);

      await _tapVisible(tester, find.text('Confirm'));
      await _flushUi(tester);

      expect(find.text('Couldn’t save this food. Try again.'), findsOneWidget);
      expect(find.byType(AddFoodEntryScreen), findsOneWidget);
      expect(bloc.state.meals, isEmpty);
      await _dismissToasts(tester);

      await _tapVisible(tester, find.text('Confirm'));
      await _flushUi(tester);
      await _settleRoute(tester);
      expect(repository.saveAttempts, 2);
      expect(bloc.state.meals, hasLength(1));
    });

    testWidgets('needs a valid amount like Edit entry', (tester) async {
      final repository = _FlakyMealsRepository();
      await _openFoodEntry(tester, repository);

      await tester.enterText(
        find.descendant(
          of: find
              .ancestor(of: find.text('Amount'), matching: find.byType(Column))
              .first,
          matching: find.byType(TextField),
        ),
        '0',
      );
      await tester.pump();
      await _tapVisible(tester, find.text('Confirm'));
      await _flushUi(tester);

      expect(find.text('Enter a valid amount greater than 0.'), findsOneWidget);
      expect(repository.saveAttempts, 0);
      await _dismissToasts(tester);
    });
  });

  testWidgets('Edit entry needs a selected food with a valid amount', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository();
    final bloc = await _openFoodEntry(tester, repository);

    await tester.enterText(
      find.descendant(
        of: find
            .ancestor(of: find.text('Amount'), matching: find.byType(Column))
            .first,
        matching: find.byType(TextField),
      ),
      '0',
    );
    await tester.pump();
    await _tapVisible(tester, find.text('Edit entry'));
    await _flushUi(tester);

    expect(find.text('Enter a valid amount greater than 0.'), findsOneWidget);
    expect(find.textContaining('review-route'), findsNothing);
    expect(bloc.state.draft, isNull);
    await _dismissToasts(tester);
  });

  testWidgets('Show all opens the full results on a separate screen', (
    tester,
  ) async {
    await _openFoodEntry(tester, _FlakyMealsRepository(), query: '');

    final showAll = find.bySemanticsLabel(RegExp(r'^Show all \d+ results$'));
    expect(showAll, findsOneWidget);
    final before = find.byTooltip(RegExp('to favorites')).evaluate().length;
    expect(before, AddFoodEntryScreen.collapsedResultCount);

    await _tapVisible(tester, showAll);
    await _flushUi(tester);

    // Separate screen with every result; Add Manually is not extended.
    expect(find.byType(FoodSearchResultsScreen), findsOneWidget);
    expect(find.text('All results'), findsOneWidget);
    final list = find.byType(ListView);
    final last = find.text('Boiled or poached eggs');
    await tester.scrollUntilVisible(
      last,
      200,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    expect(last, findsOneWidget);

    // Picking a food returns it to Add Manually as the selected food.
    await tester.tap(last);
    await _flushUi(tester);
    await _settleRoute(tester);
    expect(find.byType(FoodSearchResultsScreen), findsNothing);
    expect(find.text('Portion for Boiled or poached eggs'), findsOneWidget);
    // The picked food stays visible in the short list.
    expect(find.text('Boiled or poached eggs'), findsWidgets);
    expect(
      find.byTooltip(RegExp('to favorites')).evaluate().length,
      AddFoodEntryScreen.collapsedResultCount,
    );
  });

  testWidgets('Back from the results screen keeps the current selection', (
    tester,
  ) async {
    await _openFoodEntry(tester, _FlakyMealsRepository(), query: '');
    final selectedBefore = find.textContaining(RegExp(r'^Portion for '));
    final label = (tester.widget<Text>(selectedBefore)).data;

    await _tapVisible(
      tester,
      find.bySemanticsLabel(RegExp(r'^Show all \d+ results$')),
    );
    await _flushUi(tester);
    await tester.tap(find.text('Back'));
    await _flushUi(tester);
    await _settleRoute(tester);

    expect(find.byType(FoodSearchResultsScreen), findsNothing);
    expect(find.text(label!), findsOneWidget);
  });

  testWidgets('a favorite starred on the results screen shows here too', (
    tester,
  ) async {
    await _openFoodEntry(tester, _FlakyMealsRepository(), query: '');
    await _tapVisible(
      tester,
      find.bySemanticsLabel(RegExp(r'^Show all \d+ results$')),
    );
    await _flushUi(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(FoodSearchResultsScreen),
        matching: find.byTooltip('Add Salmon fillet to favorites'),
      ),
    );
    await _flushUi(tester);
    expect(
      find.descendant(
        of: find.byType(FoodSearchResultsScreen),
        matching: find.byTooltip('Remove Salmon fillet from favorites'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Back'));
    await _flushUi(tester);
    await _settleRoute(tester);

    await _tapVisible(tester, find.text('Favorites'));
    await _flushUi(tester);
    expect(find.text('Salmon fillet'), findsOneWidget);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _openFoodEntry(tester, _FlakyMealsRepository(), query: '');
          tester.view.physicalSize = size;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pump();
          expect(tester.takeException(), isNull);

          await tester.runAsync(
            () => Scrollable.ensureVisible(
              tester.element(find.text('Edit entry')),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          await _tapVisible(
            tester,
            find.bySemanticsLabel(RegExp(r'^Show all \d+ results$')),
          );
          await _flushUi(tester);
          expect(find.byType(FoodSearchResultsScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('a star added on another device shows while the screen is open', (
    tester,
  ) async {
    final auth = InMemoryAuthRepository();
    await tester.runAsync(
      () => auth.signIn(email: 'a@test.com', password: 'Password1'),
    );
    final remote = FakeFavoriteFoodsRemote();
    final nutrition = InMemoryNutritionRepository(
      authRepository: auth,
      favoriteFoodsRemote: remote,
    );
    addTearDown(nutrition.dispose);
    await _openFoodEntry(tester, _FlakyMealsRepository(), nutrition: nutrition);
    expect(find.byTooltip('Add Grilled chicken to favorites'), findsOneWidget);

    remote.otherDevice('a@test.com', {'grilled-chicken'});
    await _flushUi(tester);

    expect(
      find.byTooltip('Remove Grilled chicken from favorites'),
      findsOneWidget,
    );
  });

  group('Create custom food with AI', () {
    Future<void> openDialog(
      WidgetTester tester,
      FakeFoodEstimateRemote remote,
    ) async {
      await _openFoodEntry(
        tester,
        _FlakyMealsRepository(),
        query: '',
        foodRemote: remote,
      );
      await _tapVisible(tester, find.text('Create custom food'));
      await tester.pumpAndSettle();
    }

    String fieldText(WidgetTester tester, String label) => tester
        .widget<TextField>(find.widgetWithText(TextField, label))
        .controller!
        .text;

    testWidgets('Fill in with AI corrects the name and fills the values', (
      tester,
    ) async {
      final remote = FakeFoodEstimateRemote({'koshary': koshariJson});
      await openDialog(tester, remote);

      await tester.enterText(
        find.widgetWithText(TextField, 'Food name'),
        'koshary',
      );
      await tester.tap(find.text('Fill in with AI'));
      await _flushUi(tester);

      expect(remote.asked, ['koshary']);
      expect(fieldText(tester, 'Food name'), 'Koshari');
      expect(fieldText(tester, 'kcal'), '160');
      expect(fieldText(tester, 'Protein g'), '5.5');
      expect(fieldText(tester, 'Carbs g'), '29');
      expect(fieldText(tester, 'Fat g'), '2.8');

      await tester.tap(find.text('Use food'));
      await tester.pumpAndSettle();
      expect(find.text('Portion for Koshari'), findsOneWidget);
    });

    testWidgets('a name that is not a food is flagged on the name field', (
      tester,
    ) async {
      await openDialog(tester, FakeFoodEstimateRemote({'my table': null}));

      await tester.enterText(
        find.widgetWithText(TextField, 'Food name'),
        'my table',
      );
      await tester.tap(find.text('Fill in with AI'));
      await _flushUi(tester);

      expect(find.textContaining('doesn’t look like a food'), findsOneWidget);
      expect(fieldText(tester, 'Food name'), 'my table');
    });

    testWidgets('without the AI the values stay for the user to enter', (
      tester,
    ) async {
      await openDialog(
        tester,
        FakeFoodEstimateRemote(
          const {},
          failure: FoodEstimateFailure.unavailable,
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Food name'),
        'koshary',
      );
      await tester.tap(find.text('Fill in with AI'));
      await _flushUi(tester);

      expect(find.textContaining('Enter the values yourself'), findsOneWidget);
      expect(fieldText(tester, 'kcal'), '180');
    });

    testWidgets('the AI button is hidden without the AI service', (
      tester,
    ) async {
      await _openFoodEntry(tester, _FlakyMealsRepository(), query: '');
      await _tapVisible(tester, find.text('Create custom food'));
      await tester.pumpAndSettle();

      expect(find.text('Fill in with AI'), findsNothing);
    });
  });
}
