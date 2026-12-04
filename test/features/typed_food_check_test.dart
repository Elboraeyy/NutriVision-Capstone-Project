import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/core/utils/allergens.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_screen.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/datasources/food_estimate_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/ai_food_estimate_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/in_memory_nutrition_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/entities/food_estimate_exception.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/entities/food_nutrition_item.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/repositories/food_estimate_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/estimate_food_nutrition.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/find_best_food_match.dart';

// AI check of typed foods (meal review: "Add a missed food" and renaming a
// food). Plan: agents/tests/features/typed_food_check.md.

const _koshari = FoodNutritionItem(
  id: 'ai:koshari',
  name: 'Koshari',
  category: 'Estimated',
  caloriesPer100g: 160,
  proteinPer100g: 5.5,
  carbsPer100g: 29,
  fatPer100g: 2.8,
);

/// Food check that answers from [answers] (null: not a food), or throws
/// [failure]; it waits for [gate] when one is set.
class _FakeFoodEstimates implements FoodEstimateRepository {
  _FakeFoodEstimates({this.answers = const {}, this.failure});

  final Map<String, FoodNutritionItem?> answers;
  final FoodEstimateFailure? failure;
  Completer<void>? gate;
  final asked = <String>[];

  @override
  Future<FoodNutritionItem?> estimate(String name) async {
    asked.add(name);
    final pending = gate;
    if (pending != null) await pending.future;
    final failing = failure;
    if (failing != null) throw FoodEstimateException(failing);
    return answers[name];
  }
}

MealsBloc _bloc(FoodEstimateRepository estimates) {
  final meals = InMemoryMealsRepository(seedDefaultIfEmpty: false);
  final bloc = MealsBloc(
    getRecentMeals: GetRecentMeals(meals),
    saveMeal: SaveMeal(meals),
    deleteMeal: DeleteMeal(meals),
    findBestFoodMatch: FindBestFoodMatch(InMemoryNutritionRepository()),
    estimateFoodNutrition: EstimateFoodNutrition(estimates),
  );
  addTearDown(bloc.close);
  return bloc;
}

/// What "Add a missed food" sends: a typed name and grams, default values.
MealFoodItem _typed(String name, {String amount = '200'}) =>
    MealFoodItem(name: name, amount: amount);

Future<MealsState> _settled(MealsBloc bloc) async {
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return bloc.state;
}

/// Remote that answers from [answers] and counts calls.
class _FakeRemote implements FoodEstimateRemoteDataSource {
  _FakeRemote(this.answers);

  final Map<String, Map<String, dynamic>?> answers;
  int calls = 0;

  @override
  Future<Map<String, dynamic>?> estimate(String name) async {
    calls++;
    return answers[name];
  }
}

void main() {
  group('MealsBloc typed food check', () {
    test(
      'a typed food not in the catalog gets the AI name and nutrition',
      () async {
        final estimates = _FakeFoodEstimates(answers: {'koshary': _koshari});
        final bloc = _bloc(estimates);

        bloc
          ..add(const MealManualDraftStarted(category: 'Lunch'))
          ..add(MealDraftFoodAdded(_typed('koshary')));
        final state = await _settled(bloc);

        expect(estimates.asked, ['koshary']);
        final food = state.draft!.foods.single;
        expect(food.name, 'Koshari');
        expect(food.amount, '200');
        expect(food.caloriesPer100g, 160);
        expect(food.proteinPer100g, 5.5);
        expect(food.carbsPer100g, 29);
        expect(food.fatPer100g, 2.8);
        expect(food.warning, isFalse);
        expect(state.notice, isNull);
        expect(state.checkingFood, isFalse);
      },
    );

    test('an exact catalog name keeps the catalog values without AI', () async {
      final estimates = _FakeFoodEstimates();
      final bloc = _bloc(estimates);

      bloc
        ..add(const MealManualDraftStarted(category: 'Lunch'))
        ..add(MealDraftFoodAdded(_typed('grilled chicken')));
      final state = await _settled(bloc);

      expect(estimates.asked, isEmpty);
      final food = state.draft!.foods.single;
      expect(food.name, 'Grilled chicken');
      expect(food.caloriesPer100g, isNot(130));
    });

    test('a loose catalog match is checked with AI instead', () async {
      // "chicken liver" used to match "Grilled chicken" by its first word.
      const liver = FoodNutritionItem(
        id: 'ai:chicken liver',
        name: 'Chicken liver',
        category: 'Estimated',
        caloriesPer100g: 167,
        proteinPer100g: 24,
        carbsPer100g: 0.9,
        fatPer100g: 6.5,
      );
      final estimates = _FakeFoodEstimates(answers: {'chicken liver': liver});
      final bloc = _bloc(estimates);

      bloc
        ..add(const MealManualDraftStarted(category: 'Lunch'))
        ..add(MealDraftFoodAdded(_typed('chicken liver')));
      final state = await _settled(bloc);

      expect(state.draft!.foods.single.name, 'Chicken liver');
      expect(state.draft!.foods.single.caloriesPer100g, 167);
    });

    test('a food picked from the catalog is not sent to AI', () async {
      final estimates = _FakeFoodEstimates();
      final bloc = _bloc(estimates);

      bloc
        ..add(const MealManualDraftStarted(category: 'Lunch'))
        ..add(
          const MealDraftFoodAdded(
            MealFoodItem(
              name: 'Something custom',
              amount: '100',
              caloriesPer100g: 250,
            ),
          ),
        );
      final state = await _settled(bloc);

      expect(estimates.asked, isEmpty);
      expect(state.draft!.foods.single.caloriesPer100g, 250);
    });

    test('a name that is not a food is not added and says why', () async {
      final estimates = _FakeFoodEstimates(answers: {'my table': null});
      final bloc = _bloc(estimates);

      bloc.add(const MealManualDraftStarted(category: 'Lunch'));
      await _settled(bloc);
      final counter = bloc.state.noticeCounter;
      bloc.add(MealDraftFoodAdded(_typed('my table')));
      final state = await _settled(bloc);

      expect(state.draft!.foods, isEmpty);
      expect(state.notice, contains('doesn’t look like a food'));
      expect(state.noticeCounter, counter + 1);
    });

    test(
      'without the AI the food is added as a flagged rough estimate',
      () async {
        final estimates = _FakeFoodEstimates(
          failure: FoodEstimateFailure.unavailable,
        );
        final bloc = _bloc(estimates);

        bloc
          ..add(const MealManualDraftStarted(category: 'Lunch'))
          ..add(MealDraftFoodAdded(_typed('koshary')));
        final state = await _settled(bloc);

        final food = state.draft!.foods.single;
        expect(food.name, 'Koshary'); // capital first letter (2026-12-03)
        expect(food.warning, isTrue);
        expect(state.notice, contains('rough estimate'));
        expect(state.noticeCounter, 1);
      },
    );

    test('the quota limit says so', () async {
      final bloc = _bloc(
        _FakeFoodEstimates(failure: FoodEstimateFailure.quota),
      );

      bloc
        ..add(const MealManualDraftStarted(category: 'Lunch'))
        ..add(MealDraftFoodAdded(_typed('koshary')));
      final state = await _settled(bloc);

      expect(state.notice, contains('limit'));
      expect(state.draft!.foods.single.warning, isTrue);
    });

    test('checkingFood is true only while the AI answers', () async {
      final estimates = _FakeFoodEstimates(answers: {'koshary': _koshari})
        ..gate = Completer<void>();
      final bloc = _bloc(estimates);

      bloc
        ..add(const MealManualDraftStarted(category: 'Lunch'))
        ..add(MealDraftFoodAdded(_typed('koshary')));
      final waiting = await _settled(bloc);
      expect(waiting.checkingFood, isTrue);
      expect(waiting.draft!.foods, isEmpty);

      estimates.gate!.complete();
      final done = await _settled(bloc);
      expect(done.checkingFood, isFalse);
      expect(done.draft!.foods.single.name, 'Koshari');
    });

    test('renaming a food checks the new name with AI', () async {
      final estimates = _FakeFoodEstimates(answers: {'koshary': _koshari});
      final bloc = _bloc(estimates);

      bloc
        ..add(const MealManualDraftStarted(category: 'Lunch'))
        ..add(
          const MealDraftFoodAdded(
            MealFoodItem(
              name: 'Rice',
              amount: '250',
              unit: 'g',
              caloriesPer100g: 130,
              proteinPer100g: 2.7,
              carbsPer100g: 28,
              fatPer100g: 0.3,
            ),
          ),
        );
      await _settled(bloc);
      bloc.add(const MealDraftFoodUpdated(index: 0, name: 'koshary'));
      final state = await _settled(bloc);

      final food = state.draft!.foods.single;
      expect(food.name, 'Koshari');
      expect(food.amount, '250');
      expect(food.caloriesPer100g, 160);
    });

    test('renaming to something that is not a food keeps the food', () async {
      final estimates = _FakeFoodEstimates(answers: {'a chair': null});
      final bloc = _bloc(estimates);

      bloc
        ..add(const MealManualDraftStarted(category: 'Lunch'))
        ..add(MealDraftFoodAdded(_typed('grilled chicken')));
      final before = (await _settled(bloc)).draft!.foods.single;
      bloc.add(const MealDraftFoodUpdated(index: 0, name: 'a chair'));
      final state = await _settled(bloc);

      expect(state.draft!.foods.single.name, before.name);
      expect(state.draft!.foods.single.caloriesPer100g, before.caloriesPer100g);
      expect(state.notice, contains('doesn’t look like a food'));
    });
  });

  group('AiFoodEstimateRepository', () {
    const koshariJson = {
      'name': 'Koshari',
      'caloriesPer100g': 160,
      'proteinPer100g': 5.5,
      'carbsPer100g': 29,
      'fatPer100g': 2.8,
    };

    test('maps the checked food and detects allergens', () async {
      final repository = AiFoodEstimateRepository(
        remote: _FakeRemote({
          'peanut butter toast': {
            'name': 'Peanut butter toast',
            'caloriesPer100g': 380,
            'proteinPer100g': 13,
            'carbsPer100g': 40,
            'fatPer100g': 19,
          },
        }),
      );

      final food = await repository.estimate('peanut butter toast');

      expect(food!.name, 'Peanut butter toast');
      expect(food.category, 'Estimated');
      expect(food.caloriesPer100g, 380);
      expect(food.allergens, contains(Allergens.peanuts));
    });

    test('asks once per name', () async {
      final remote = _FakeRemote({'koshary': koshariJson});
      final repository = AiFoodEstimateRepository(remote: remote);

      await repository.estimate('koshary');
      await repository.estimate('  Koshary ');

      expect(remote.calls, 1);
    });

    test('not a food returns null', () async {
      final repository = AiFoodEstimateRepository(
        remote: _FakeRemote({'my table': null}),
      );

      expect(await repository.estimate('my table'), isNull);
    });

    test('impossible numbers are refused as unavailable', () async {
      for (final bad in [
        {...koshariJson, 'caloriesPer100g': 2000},
        {...koshariJson, 'proteinPer100g': -1},
        {...koshariJson, 'carbsPer100g': 'lots'},
        {...koshariJson, 'proteinPer100g': 60, 'carbsPer100g': 60},
        {...koshariJson, 'name': '  '},
      ]) {
        final repository = AiFoodEstimateRepository(
          remote: _FakeRemote({'koshary': bad}),
        );
        await expectLater(
          repository.estimate('koshary'),
          throwsA(
            isA<FoodEstimateException>().having(
              (e) => e.failure,
              'failure',
              FoodEstimateFailure.unavailable,
            ),
          ),
        );
      }
    });

    test('without a remote the check is unavailable', () async {
      await expectLater(
        AiFoodEstimateRepository().estimate('koshary'),
        throwsA(isA<FoodEstimateException>()),
      );
    });
  });

  testWidgets('the review shows a check in progress, then the notice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final estimates = _FakeFoodEstimates(answers: {'my table': null})
      ..gate = Completer<void>();
    final bloc = _bloc(estimates);
    await tester.runAsync(() async {
      bloc.add(const MealManualDraftStarted(category: 'Lunch'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const MealScreen(mode: 'manual'),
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
    await tester.pump();

    await tester.runAsync(() async {
      bloc.add(MealDraftFoodAdded(_typed('my table')));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final checking = find.text('Checking food…').evaluate().length;
    // Release the check before asserting, so a failure cannot hang the test.
    await tester.runAsync(() async {
      estimates.gate!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    expect(checking, 1);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Checking food…'), findsNothing);
    expect(find.textContaining('doesn’t look like a food'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });
}
