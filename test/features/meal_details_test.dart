import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/in_memory_nutrition_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/find_best_food_match.dart';
import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meals/data/models/scanned_meal_mapper.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_details_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_screen.dart';
import 'package:nutrivision_capstone_project/main.dart';

import 'fakes/meal_scan_fakes.dart';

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

LoggedMeal _meal({bool isEaten = true}) {
  final now = DateTime.now();
  return LoggedMeal(
    id: 'details-meal',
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
      MealFoodItem(name: 'Grilled chicken breast', amount: '100'),
      MealFoodItem(name: 'Cooked quinoa', amount: '150'),
    ],
    isEaten: isEaten,
    loggedAt: DateTime(now.year, now.month, now.day, 12, 30),
  );
}

/// Meals repository whose next [failuresLeft] saves throw.
class _FlakyMealsRepository extends InMemoryMealsRepository {
  _FlakyMealsRepository({this.failuresLeft = 0, super.initialMeals})
    : super(seedDefaultIfEmpty: false);

  int failuresLeft;
  int saveAttempts = 0;

  /// When set, saves wait for it, keeping a save "in flight".
  Completer<void>? gate;

  @override
  Future<void> saveMeal(LoggedMeal meal) async {
    saveAttempts++;
    final pending = gate;
    if (pending != null) await pending.future;
    if (failuresLeft > 0) {
      failuresLeft--;
      throw Exception('storage unavailable');
    }
    return super.saveMeal(meal);
  }
}

/// Pumps Meal Details alone with a [MealsBloc] over [repository].
Future<MealsBloc> _pumpDetails(
  WidgetTester tester,
  _FlakyMealsRepository repository, {
  String? mealId,
  String? mode,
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
  if (mode == 'scan') {
    // The estimate a photo scan would have produced.
    bloc.add(
      MealScanResultReady(ScannedMealMapper.fromJson(chickenBowlScan())!),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  }
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => MealDetailsScreen(mealId: mealId, mode: mode),
      ),
      GoRoute(
        path: '/home',
        name: 'home',
        builder: (_, _) => const SizedBox.shrink(),
      ),
      GoRoute(
        path: '/meals/diary',
        name: 'food-diary',
        builder: (_, _) => const SizedBox.shrink(),
      ),
      GoRoute(
        path: '/meals/review',
        name: 'meal-review',
        builder: (_, state) =>
            Text('review:${state.uri.queryParameters['mode']}'),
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

void main() {
  testWidgets('a logged meal shows the Figma sections with its own data', (
    tester,
  ) async {
    await _pumpDetails(
      tester,
      _FlakyMealsRepository(initialMeals: [_meal()]),
      mealId: 'details-meal',
    );

    expect(find.text('Meal details'), findsOneWidget);
    expect(find.textContaining('Lunch at 12:30 PM'), findsOneWidget);
    expect(find.text('Eaten · Included in daily totals'), findsOneWidget);
    expect(find.text('Chicken & quinoa bowl'), findsOneWidget);
    expect(find.text('1 bowl · Logged at 12:30 PM'), findsOneWidget);
    expect(find.text('Estimated nutrition'), findsOneWidget);
    expect(find.text('520'), findsOneWidget);
    expect(find.text('40 g'), findsOneWidget);
    expect(find.text('What’s in your bowl'), findsOneWidget);
    expect(find.text('Estimated portions · 2 items'), findsOneWidget);
    expect(find.text('Grilled chicken breast'), findsOneWidget);
    expect(find.text('150 g'), findsOneWidget);
    expect(find.text('Edit entry'), findsOneWidget);
    expect(find.text('Delete meal'), findsOneWidget);
    expect(
      find.text('Nutrition estimates, not medical advice.'),
      findsOneWidget,
    );
    // No undo control exists, so the screen must not promise one.
    expect(find.textContaining('Undo'), findsNothing);
  });

  testWidgets('a planned meal is not labelled as counted in daily totals', (
    tester,
  ) async {
    await _pumpDetails(
      tester,
      _FlakyMealsRepository(initialMeals: [_meal(isEaten: false)]),
      mealId: 'details-meal',
    );

    expect(find.text('Planned · Not in daily totals'), findsOneWidget);
    expect(find.text('Eaten · Included in daily totals'), findsNothing);
  });

  testWidgets(
    'Edit entry starts an edit draft for this meal and opens review',
    (tester) async {
      final bloc = await _pumpDetails(
        tester,
        _FlakyMealsRepository(initialMeals: [_meal()]),
        mealId: 'details-meal',
      );

      await _tapVisible(tester, find.text('Edit entry'));
      await _flushUi(tester);

      expect(bloc.state.draft?.editingMealId, 'details-meal');
      expect(find.text('review:edit'), findsOneWidget);
    },
  );

  testWidgets('Delete meal confirms, then removes only this meal', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository(initialMeals: [_meal()]);
    await _pumpDetails(tester, repository, mealId: 'details-meal');

    await _tapVisible(tester, find.text('Delete meal'));
    await _flushUi(tester);
    expect(find.text('Delete meal?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await _flushUi(tester);

    expect(await repository.getRecentMeals(), isEmpty);
    expect(find.text('Meal removed from your diary.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('scan flow: Make it your meal → Meal details review, where '
      'repeated taps on Confirm & save save one meal', (tester) async {
    SharedPreferences.setMockInitialValues({});
    _setPhoneViewport(tester);
    AppRouter.router.go('/home');
    await tester.pumpWidget(const NutriVisionApp());
    await _flushUi(tester);
    // The estimate a photo scan would have produced, then the review step
    // the Analyzing screen leads to.
    tester
        .element(find.byType(Scaffold).first)
        .read<MealsBloc>()
        .add(
          MealScanResultReady(ScannedMealMapper.fromJson(chickenBowlScan())!),
        );
    await _flushUi(tester);
    AppRouter.router.pushNamed(
      'meal-review',
      queryParameters: {'mode': 'scan'},
    );
    await _flushUi(tester);

    // Figma flow: the AI results are corrected first.
    expect(find.byType(MealScreen), findsOneWidget);
    expect(find.text('Make it your meal'), findsOneWidget);
    await _tapVisible(tester, find.text('Review meal details'));
    await _flushUi(tester);

    expect(find.byType(MealDetailsScreen), findsOneWidget);
    expect(find.text('AI scan review · Not yet in diary'), findsNothing);
    expect(find.text('Delete meal'), findsOneWidget);
    expect(find.text('Edit meal'), findsNothing);
    final bloc = tester
        .element(find.byType(MealDetailsScreen))
        .read<MealsBloc>();
    final before = bloc.state.meals.length;

    final add = find.text('Confirm & save');
    await _tapVisible(tester, add);
    await tester.pump();
    if (add.evaluate().isNotEmpty) {
      await tester.tap(add, warnIfMissed: false);
    }
    await _flushUi(tester);
    await _flushUi(tester);

    expect(bloc.state.meals.length, before + 1);
    // One confirmation: Make it your meal underneath does not show another.
    expect(find.text('Meal saved to diary'), findsOneWidget);

    Navigator.of(tester.element(find.text('Meal saved to diary'))).pop();
    await _flushUi(tester);
    expect(find.text('Meal saved to diary'), findsNothing);
    expect(find.text('Added to diary'), findsOneWidget);
    await _tapVisible(tester, find.text('Added to diary'));
    await _flushUi(tester);
    expect(bloc.state.meals.length, before + 1);
  });

  testWidgets('review: Confirm & save is disabled while a save is in flight', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository()..gate = Completer<void>();
    final bloc = await _pumpDetails(tester, repository, mode: 'scan');
    final add = find.text('Confirm & save');

    await _tapVisible(tester, add);
    await tester.pump();
    await tester.tap(add, warnIfMissed: false);
    await tester.pump();
    await tester.tap(add, warnIfMissed: false);
    await tester.pump();

    expect(repository.saveAttempts, 1);

    repository.gate!.complete();
    await _flushUi(tester);
    await _flushUi(tester);

    expect(repository.saveAttempts, 1);
    expect(bloc.state.meals, hasLength(1));
    expect(find.text('Meal saved to diary'), findsOneWidget);
  });

  testWidgets(
    'review: two failed saves show an error and re-enable Confirm & save, then a retry saves once',
    (tester) async {
      final repository = _FlakyMealsRepository(failuresLeft: 2);
      final bloc = await _pumpDetails(tester, repository, mode: 'scan');
      const error = 'Couldn’t add this meal to your diary. Try again.';
      final add = find.text('Confirm & save');

      for (var attempt = 1; attempt <= 2; attempt++) {
        await _tapVisible(tester, add);
        await _flushUi(tester);

        expect(repository.saveAttempts, attempt);
        expect(find.text(error), findsOneWidget);
        expect(find.byType(MealDetailsScreen), findsOneWidget);
        expect(bloc.state.meals, isEmpty);
        expect(bloc.state.draft, isNotNull);

        await tester.pump(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 500));
      }

      await _tapVisible(tester, add);
      await _flushUi(tester);
      await _flushUi(tester);

      expect(repository.saveAttempts, 3);
      expect(bloc.state.meals, hasLength(1));
      expect(find.text(error), findsNothing);
      expect(find.text('Meal saved to diary'), findsOneWidget);
    },
  );

  testWidgets('review: Delete meal confirms, then discards the unsaved meal', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository();
    final bloc = await _pumpDetails(tester, repository, mode: 'scan');
    expect(bloc.state.draft, isNotNull);
    expect(
      find.text(
        'You’ll be asked to confirm before deleting. Nothing is added to '
        'your diary until you confirm.',
      ),
      findsOneWidget,
    );

    await _tapVisible(tester, find.text('Delete meal'));
    await _flushUi(tester);
    expect(find.text('Delete meal?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await _flushUi(tester);

    expect(bloc.state.draft, isNull);
    expect(repository.saveAttempts, 0);
    expect(await repository.getRecentMeals(), isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MealDetailsScreen), findsNothing);
    expect(
      find.text('Meal deleted. Nothing was added to your diary.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));
  });
}
