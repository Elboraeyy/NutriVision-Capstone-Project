import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/entities/food_estimate_exception.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/entities/food_nutrition_item.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/repositories/food_estimate_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/domain/usecases/estimate_food_nutrition.dart';
import 'package:nutrivision_capstone_project/features/nutrition/presentation/cubit/food_check_cubit.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/widgets/onboarding_widgets.dart';
import 'package:nutrivision_capstone_project/main.dart';

import 'fakes/food_estimate_fakes.dart';

// AI check of typed foods, phase 2: custom favorite foods and "Create custom
// food". Plan: agents/tests/features/typed_food_check.md.

const _koshari = FoodNutritionItem(
  id: 'ai:koshary',
  name: 'Koshari',
  category: 'Estimated',
  caloriesPer100g: 160,
  proteinPer100g: 5.5,
  carbsPer100g: 29,
  fatPer100g: 2.8,
);

class _Estimates implements FoodEstimateRepository {
  _Estimates({this.answers = const {}, this.failure});

  final Map<String, FoodNutritionItem?> answers;
  final FoodEstimateFailure? failure;
  Completer<void>? gate;

  @override
  Future<FoodNutritionItem?> estimate(String name) async {
    final pending = gate;
    if (pending != null) await pending.future;
    final failing = failure;
    if (failing != null) throw FoodEstimateException(failing);
    return answers[name];
  }
}

FoodCheckCubit _cubit(FoodEstimateRepository estimates) {
  final cubit = FoodCheckCubit(
    estimateFoodNutrition: EstimateFoodNutrition(estimates),
  );
  addTearDown(cubit.close);
  return cubit;
}

Future<void> _flush(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _openPreferences(
  WidgetTester tester,
  FakeFoodEstimateRemote remote,
) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  AppRouter.router.go('/onboarding/preferences');
  await tester.pumpWidget(NutriVisionApp(foodEstimateRemoteDataSource: remote));
  await _flush(tester);
}

Future<void> _addCustomFavorite(WidgetTester tester, String name) async {
  await tester.tap(find.text('Add custom food'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, name);
  await tester.tap(find.text('Add'));
  await _flush(tester);
}

void main() {
  group('FoodCheckCubit', () {
    test('a food gets the AI name; the state is true while checking', () async {
      final estimates = _Estimates(answers: {'koshary': _koshari})
        ..gate = Completer<void>();
      final cubit = _cubit(estimates);

      final pending = cubit.check('  koshary ');
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state, isTrue);
      estimates.gate!.complete();
      final result = await pending;

      expect(result.outcome, FoodCheckOutcome.checked);
      expect(result.name, 'Koshari');
      expect(result.food, _koshari);
      expect(cubit.state, isFalse);
    });

    test('not a food, unavailable and quota keep the typed name', () async {
      final notFood = await _cubit(
        _Estimates(answers: {'my table': null}),
      ).check('my table');
      expect(notFood.outcome, FoodCheckOutcome.notFood);
      expect(notFood.isFood, isFalse);

      final unavailable = await _cubit(
        _Estimates(failure: FoodEstimateFailure.unavailable),
      ).check('koshary');
      expect(unavailable.outcome, FoodCheckOutcome.unavailable);
      expect(unavailable.name, 'koshary');
      expect(unavailable.isFood, isTrue);

      final quota = await _cubit(
        _Estimates(failure: FoodEstimateFailure.quota),
      ).check('koshary');
      expect(quota.outcome, FoodCheckOutcome.quota);
    });

    test('without the AI service nothing is checked', () async {
      final cubit = FoodCheckCubit();
      addTearDown(cubit.close);

      expect(cubit.canCheck, isFalse);
      final result = await cubit.check(' koshary ');
      expect(result.outcome, FoodCheckOutcome.notChecked);
      expect(result.name, 'koshary');
    });
  });

  group('Onboarding "Add custom food"', () {
    testWidgets('adds the corrected name, selected', (tester) async {
      final remote = FakeFoodEstimateRemote({'koshary': koshariJson});
      await _openPreferences(tester, remote);

      await _addCustomFavorite(tester, 'koshary');

      expect(remote.asked, ['koshary']);
      final chip = find.widgetWithText(OnboardingChoiceChip, 'Koshari');
      expect(chip, findsOneWidget);
      expect(tester.widget<OnboardingChoiceChip>(chip).selected, isTrue);
      expect(find.text('koshary'), findsNothing);
    });

    testWidgets('a name that is not a food stays in the dialog with a reason', (
      tester,
    ) async {
      await _openPreferences(
        tester,
        FakeFoodEstimateRemote({'my table': null}),
      );

      await _addCustomFavorite(tester, 'my table');

      expect(find.textContaining('doesn’t look like a food'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.widgetWithText(OnboardingChoiceChip, 'my table'),
        findsNothing,
      );
    });

    testWidgets('without the AI the typed name is added with a warning', (
      tester,
    ) async {
      await _openPreferences(
        tester,
        FakeFoodEstimateRemote(
          const {},
          failure: FoodEstimateFailure.unavailable,
        ),
      );

      await _addCustomFavorite(tester, 'koshary');

      expect(
        find.widgetWithText(OnboardingChoiceChip, 'koshary'),
        findsOneWidget,
      );
      expect(find.textContaining('added as you typed it'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
    });
  });
}
