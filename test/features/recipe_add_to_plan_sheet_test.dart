import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:nutrivision_capstone_project/features/recommendations/presentation/widgets/recipe_add_to_plan_sheet.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/widgets/recipe_details_widgets.dart';

// "Add to Meal Plan" sheet (Popup Confirmation 2).
// Plan: agents/tests/features/recipe_add_to_plan_sheet.md.

const _recipe = fallbackDetailsRecipe; // Lemon salmon & couscous.

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
}

class _PlanRepository extends InMemoryMealPlanRepository {
  _PlanRepository()
    : super(recommendationsRepository: InMemoryRecommendationsRepository());

  bool fail = false;

  @override
  Future<void> addMealToDate(DateTime date, PlannedMeal meal) {
    if (fail) throw Exception('storage offline');
    return super.addMealToDate(date, meal);
  }
}

class _Harness {
  _Harness(this.repository, this.bloc);

  final _PlanRepository repository;
  final MealPlanBloc bloc;
}

/// Opens a host screen whose button shows the sheet, then opens it.
Future<_Harness> _open(
  WidgetTester tester, {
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

  final repository = _PlanRepository();
  final bloc = MealPlanBloc(
    getMealPlan: GetMealPlan(repository),
    generateAiMealPlan: GenerateAiMealPlan(repository),
    cycleAlternativeMeal: CycleAlternativeMeal(repository),
    approveMealPlan: ApproveMealPlan(repository),
    addMealToPlan: AddMealToPlan(repository),
    repository: repository,
  );
  addTearDown(() async {
    await bloc.close();
    repository.dispose();
  });
  await tester.runAsync(() async {
    bloc.add(const MealPlanStarted());
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showRecipeAddToPlanSheet(
                context,
                recipe: _recipe,
                mealPlanBloc: bloc,
              ),
              child: const Text('Open sheet'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open sheet'));
  await tester.pumpAndSettle();
  return _Harness(repository, bloc);
}

Future<void> _pick(WidgetTester tester, String picker, String option) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^$picker, ')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

DateTime _day(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day).add(Duration(days: offset));
}

void main() {
  testWidgets('shows the Figma sheet for the recipe', (tester) async {
    await _open(tester);

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Lemon salmon & couscous'), findsOneWidget);
    expect(find.text('25 min · Easy'), findsOneWidget);
    for (final chip in ['420 kcal', '30 g P', '48 g C', '12 g F']) {
      expect(find.text(chip), findsOneWidget, reason: chip);
    }
    expect(
      find.bySemanticsLabel(RegExp(r'^Add Lemon salmon & couscous to your')),
      findsOneWidget,
    );
    // Lunch is the recipe's first slot; its default time is 12:30 PM.
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('Today · 12:30 PM'), findsOneWidget);
    expect(find.text('Add to Meal Plan'), findsOneWidget);
    expect(find.text('Cancel – back to recipe'), findsOneWidget);
    expect(
      find.text(
        'After adding, return to recipe or view Meal Plan. Nothing counts as '
        'eaten.',
      ),
      findsOneWidget,
    );
    // No saved allergies here, so no warning.
    expect(find.textContaining('saved as an allergy'), findsNothing);
  });

  testWidgets('meal and day pickers update the slot and time', (tester) async {
    await _open(tester);

    await _pick(tester, 'Meal', 'Dinner');
    expect(find.text('Dinner'), findsOneWidget);
    expect(find.text('Today · 7:00 PM'), findsOneWidget);

    await _pick(tester, 'Day', 'Tomorrow');
    expect(find.text('Tomorrow · 7:00 PM'), findsOneWidget);
  });

  testWidgets('adding waits for the save, confirms and closes', (tester) async {
    final harness = await _open(tester);
    await _pick(tester, 'Meal', 'Dinner');
    await _pick(tester, 'Day', 'Tomorrow');

    await tester.tap(find.text('Add to Meal Plan'));
    await _flushUi(tester);
    await _flushUi(tester);

    expect(find.byType(BottomSheet), findsNothing);
    expect(
      find.text('Added "Lemon salmon & couscous" to Dinner · Tomorrow.'),
      findsOneWidget,
    );
    final plan = await tester.runAsync(
      () => harness.repository.getMealPlanForDate(_day(1)),
    );
    final added = plan!.meals.where((m) => m.recipeId == _recipe.id).single;
    expect(added.type, 'Dinner');
    expect(added.time, '7:00 PM');
    await _settleToasts(tester);
  });

  testWidgets('a failed save keeps the sheet open with an error', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.repository.fail = true;

    await tester.tap(find.text('Add to Meal Plan'));
    await _flushUi(tester);
    await _flushUi(tester);

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(
      find.text('Couldn’t add the recipe to your plan. Try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('storage offline'), findsNothing);
    // The button is enabled again for a retry.
    expect(find.text('Add to Meal Plan'), findsOneWidget);
    await _settleToasts(tester);
  });

  testWidgets('"Cancel" closes without adding', (tester) async {
    final harness = await _open(tester);
    Future<int> mealsToday() async {
      final plan = await tester.runAsync(
        () => harness.repository.getMealPlanForDate(_day(0)),
      );
      return plan!.meals.length;
    }

    final before = await mealsToday();
    await tester.tap(find.text('Cancel – back to recipe'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    expect(await mealsToday(), before);
  });

  testWidgets('warns when the recipe contains a saved allergy', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repository = InMemoryMealPlanRepository(
      recommendationsRepository: InMemoryRecommendationsRepository(),
    );
    final bloc = MealPlanBloc(
      getMealPlan: GetMealPlan(repository),
      generateAiMealPlan: GenerateAiMealPlan(repository),
      cycleAlternativeMeal: CycleAlternativeMeal(repository),
      approveMealPlan: ApproveMealPlan(repository),
      repository: repository,
    );
    addTearDown(() async {
      await bloc.close();
      repository.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: RecipeAddToPlanSheet(
            recipe: _recipe,
            mealPlanBloc: bloc,
            userAllergies: const {'fish'},
          ),
        ),
      ),
    );

    expect(
      find.text('Contains Fish, which you’ve saved as an allergy.'),
      findsOneWidget,
    );
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
