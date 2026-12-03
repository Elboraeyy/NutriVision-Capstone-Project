import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/add_meal_to_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/approve_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/cycle_alternative_meal.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/generate_ai_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/get_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/bloc/meal_plan_bloc.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/ai_plan_generate_screen.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/edit_meal_plan_screen.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/meal_plan_screen.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'fakes/meal_plan_fixtures.dart';

void main() {
  group('InMemoryMealPlanRepository', () {
    late SharedPreferencesKeyValueStore store;
    late InMemoryOnboardingRepository onboarding;
    late InMemoryMealPlanRepository repository;

    setUp(() {
      store = SharedPreferencesKeyValueStore();
      onboarding = InMemoryOnboardingRepository(store: store);
      repository = InMemoryMealPlanRepository(
        recommendationsRepository: InMemoryRecommendationsRepository(),
        store: store,
        onboardingRepository: onboarding,
      );
    });

    tearDown(() {
      repository.dispose();
    });

    // A new account had a full plan it never made: days without a saved plan
    // were filled from the catalog automatically (owner request, 2026-12-03).
    test('a day without a saved plan is empty', () async {
      final now = DateTime.now();
      final plan = await repository.getMealPlanForDate(now);

      expect(plan.meals, isEmpty);
      expect(plan.isToday, isTrue);
      expect(plan.statusNote, 'No planned meals');
      expect(plan.nutrition.calories, 0);
      expect(
        plan.nutrition.targetCalories,
        onboarding.effectiveTargets.calories,
      );
    });

    test('an approved day keeps its personalized meals', () async {
      final plan = await approveCatalogDay(repository, DateTime.now());

      expect(plan.meals.length, 4);
      expect(plan.nutrition.calories, greaterThan(0));
      expect(plan.statusNote, contains('Approved'));
    });

    test(
      'generateAiPlan enforces user allergies and calculates dynamic targets',
      () async {
        await onboarding.complete(
          const OnboardingProfile(
            goal: 'Lose weight',
            allergies: {'Dairy', 'Fish'},
            isCompleted: true,
          ),
        );

        final start = DateTime(2026, 3, 28);
        final days = await repository.generateAiPlan(
          goal: 'Lose weight',
          startDate: start,
          durationDays: 3,
          availableFoods: ['Chicken breast', 'Chickpeas'],
          mealPattern: '3 meals + 1 snack',
        );

        expect(days, hasLength(3));
        for (var i = 0; i < days.length; i++) {
          final draft = days[i];
          expect(draft.date, DateTime(2026, 3, 28 + i));
          expect(draft.meals.length, 4);
          expect(draft.nutrition.calories, greaterThan(0));
          expect(draft.statusNote, contains('Catalog 3-day draft'));
          for (final meal in draft.meals) {
            expect(meal.allergens.toLowerCase(), isNot(contains('dairy')));
            expect(meal.allergens.toLowerCase(), isNot(contains('fish')));
            expect(meal.isLogged, isFalse);
          }
        }
      },
    );

    test('generateAiPlan returns one day per selected duration', () async {
      for (final duration in [1, 3, 7]) {
        final days = await repository.generateAiPlan(
          goal: 'Eat healthier',
          startDate: DateTime(2026, 10, 30),
          durationDays: duration,
          availableFoods: const [],
          mealPattern: '3 meals',
        );
        expect(days, hasLength(duration));
        // Consecutive dates, across the month end.
        expect(days.last.date, DateTime(2026, 10, 30 + duration - 1));
        final ids = [for (final d in days) ...d.meals.map((m) => m.id)];
        expect(ids.toSet(), hasLength(ids.length), reason: 'unique ids');
      }
    });

    test('approvePlan saves every day of a multi-day draft', () async {
      final days = await repository.generateAiPlan(
        goal: 'Eat healthier',
        startDate: DateTime(2026, 5, 4),
        durationDays: 3,
        availableFoods: const [],
        mealPattern: '3 meals',
      );
      await repository.approvePlan(days);

      final reloaded = InMemoryMealPlanRepository(
        recommendationsRepository: InMemoryRecommendationsRepository(),
        store: store,
        onboardingRepository: onboarding,
      );
      addTearDown(reloaded.dispose);
      for (final day in days) {
        final saved = await reloaded.getMealPlanForDate(day.date);
        expect(saved.statusNote, contains('Approved'));
        expect(
          saved.meals.map((m) => m.id).toList(),
          day.meals.map((m) => m.id).toList(),
        );
      }
    });

    test(
      'replaceMeal changes only the chosen meal on the chosen day',
      () async {
        final day1 = DateTime(2026, 6, 1);
        final day2 = DateTime(2026, 6, 2);
        final plan1 = await approveCatalogDay(repository, day1);
        final plan2 = await approveCatalogDay(repository, day2);
        final target = plan1.meals[1];
        final replacement = target.copyWith(title: 'Replacement bowl');

        await repository.replaceMeal(day1, target.id, replacement);

        final after1 = await repository.getMealPlanForDate(day1);
        final after2 = await repository.getMealPlanForDate(day2);
        expect(after1.meals[1].title, 'Replacement bowl');
        expect(after1.meals[1].id, target.id);
        for (final i in [0, 2, 3]) {
          expect(after1.meals[i].title, plan1.meals[i].title);
        }
        expect(
          after2.meals.map((m) => m.title).toList(),
          plan2.meals.map((m) => m.title).toList(),
        );
      },
    );

    test('planned meal ids are unique per day and slot', () async {
      final a = await approveCatalogDay(repository, DateTime(2026, 6, 1));
      final b = await approveCatalogDay(repository, DateTime(2026, 6, 4));
      final ids = [...a.meals.map((m) => m.id), ...b.meals.map((m) => m.id)];
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('cycleAlternativeMeal cycles to a safe alternative option', () async {
      final initial = await approveCatalogDay(repository, DateTime.now());
      final alt = await repository.cycleAlternativeMeal(initial.meals.first.id);

      expect(alt.type, initial.meals.first.type);
    });

    test('approvePlan persists plan across reloads', () async {
      await approveCatalogDay(repository, DateTime.now());

      final reinitialized = InMemoryMealPlanRepository(
        recommendationsRepository: InMemoryRecommendationsRepository(),
        store: store,
        onboardingRepository: onboarding,
      );
      addTearDown(reinitialized.dispose);

      final updated = await reinitialized.getMealPlanForDate(DateTime.now());
      expect(updated.statusNote, contains('Approved'));
    });
  });

  group('MealPlanBloc', () {
    late InMemoryMealPlanRepository repository;
    late MealPlanBloc bloc;

    setUp(() {
      repository = InMemoryMealPlanRepository(
        recommendationsRepository: InMemoryRecommendationsRepository(),
      );
      bloc = MealPlanBloc(
        getMealPlan: GetMealPlan(repository),
        generateAiMealPlan: GenerateAiMealPlan(repository),
        cycleAlternativeMeal: CycleAlternativeMeal(repository),
        approveMealPlan: ApproveMealPlan(repository),
        addMealToPlan: AddMealToPlan(repository),
        repository: repository,
      );
    });

    tearDown(() {
      bloc.close();
      repository.dispose();
    });

    test('initial state has correct defaults', () {
      expect(bloc.state.status, MealPlanStatus.initial);
      expect(bloc.state.activePlan, isNull);
      expect(bloc.state.draftPlan, isNull);
    });

    test('a new account starts with an empty plan', () async {
      bloc.add(const MealPlanStarted());

      await expectLater(
        bloc.stream,
        emitsInOrder([
          predicate<MealPlanState>((s) => s.status == MealPlanStatus.loading),
          predicate<MealPlanState>(
            (s) =>
                s.status == MealPlanStatus.success &&
                s.activePlan != null &&
                s.activePlan!.meals.isEmpty,
          ),
        ]),
      );
    });

    test('emits draft plan on MealPlanAiGenerationRequested', () async {
      bloc.add(const MealPlanStarted());
      await bloc.stream.firstWhere((s) => s.status == MealPlanStatus.success);

      bloc.add(const MealPlanAiGenerationRequested());

      await expectLater(
        bloc.stream,
        emitsInOrder([
          predicate<MealPlanState>((s) => s.isGeneratingAi == true),
          predicate<MealPlanState>(
            (s) =>
                s.isGeneratingAi == false &&
                s.draftPlan != null &&
                s.feedbackMessage != null,
          ),
        ]),
      );
    });

    test('generates one draft day per duration from the start date', () async {
      final start = DateTime(2026, 7, 10);
      bloc.add(
        MealPlanAiGenerationRequested(startDate: start, durationDays: 7),
      );

      final ready = await bloc.stream.firstWhere(
        (s) => !s.isGeneratingAi && s.hasDraft,
      );
      expect(ready.draftDays, hasLength(7));
      expect(ready.draftDays.first.date, start);
      expect(ready.draftDays.last.date, DateTime(2026, 7, 16));
      expect(ready.selectedDraftDayIndex, 0);
      expect(ready.draftPlan, same(ready.draftDays.first));
    });

    test('MealPlanDraftDayChanged selects another day', () async {
      bloc.add(
        MealPlanAiGenerationRequested(
          startDate: DateTime(2026, 7, 10),
          durationDays: 3,
        ),
      );
      await bloc.stream.firstWhere((s) => s.hasDraft);

      bloc.add(const MealPlanDraftDayChanged(2));
      final changed = await bloc.stream.firstWhere(
        (s) => s.selectedDraftDayIndex == 2,
      );
      expect(changed.draftPlan!.date, DateTime(2026, 7, 12));
    });

    test('replacing a draft meal updates only its own day', () async {
      bloc.add(
        MealPlanAiGenerationRequested(
          startDate: DateTime(2026, 7, 10),
          durationDays: 3,
        ),
      );
      final ready = await bloc.stream.firstWhere((s) => s.hasDraft);
      final target = ready.draftDays[2].meals[0];

      bloc.add(
        MealPlanMealReplaced(
          mealId: target.id,
          newMeal: target.copyWith(title: 'Swapped oats', calories: 111),
          isForDraft: true,
        ),
      );
      final after = await bloc.stream.firstWhere(
        (s) => s.draftDays[2].meals[0].title == 'Swapped oats',
      );
      expect(after.draftDays[0].meals, ready.draftDays[0].meals);
      expect(after.draftDays[1].meals, ready.draftDays[1].meals);
      expect(after.draftDays[2].meals[0].id, target.id);
      final kcal = after.draftDays[2].meals.fold<int>(
        0,
        (sum, m) => sum + m.calories,
      );
      expect(after.draftDays[2].nutrition.calories, kcal);
    });

    test('MealPlanApproved saves all days and clears the draft', () async {
      bloc.add(
        MealPlanAiGenerationRequested(
          startDate: DateTime(2026, 8, 1),
          durationDays: 3,
        ),
      );
      final ready = await bloc.stream.firstWhere((s) => s.hasDraft);

      bloc.add(const MealPlanApproved());
      final done = await bloc.stream.firstWhere(
        (s) => s.status == MealPlanStatus.success && !s.hasDraft,
      );
      expect(done.feedbackMessage, 'All 3 days saved to your Meal Plan.');
      for (final day in ready.draftDays) {
        final saved = await repository.getMealPlanForDate(day.date);
        expect(saved.statusNote, contains('Approved'));
      }
    });
  });

  group('Meal Plan Screens Widget Tests', () {
    late InMemoryMealPlanRepository repository;
    late MealPlanBloc bloc;

    setUp(() async {
      repository = InMemoryMealPlanRepository(
        recommendationsRepository: InMemoryRecommendationsRepository(),
      );
      // The screens show a plan the user made; a new account has none.
      await approveCatalogDay(repository, DateTime.now());
      bloc = MealPlanBloc(
        getMealPlan: GetMealPlan(repository),
        generateAiMealPlan: GenerateAiMealPlan(repository),
        cycleAlternativeMeal: CycleAlternativeMeal(repository),
        approveMealPlan: ApproveMealPlan(repository),
        addMealToPlan: AddMealToPlan(repository),
        repository: repository,
      );
      bloc.add(const MealPlanStarted());
      await bloc.stream.firstWhere((s) => s.status == MealPlanStatus.success);
    });

    tearDown(() {
      bloc.close();
      repository.dispose();
    });

    Widget createTestApp(Widget child) {
      return MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider<MealPlanBloc>.value(value: bloc, child: child),
      );
    }

    testWidgets('MealPlanScreen renders nutrition card and meals', (
      tester,
    ) async {
      // Read the approved meals from the bloc instead of hard-coding titles.
      final meals = bloc.state.activePlan!.meals;
      expect(meals, hasLength(greaterThanOrEqualTo(2)));

      await tester.pumpWidget(createTestApp(const MealPlanScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Planned nutrition'), findsOneWidget);
      expect(find.text(meals[0].title), findsOneWidget);
      expect(find.text(meals[1].title), findsOneWidget);
      expect(find.text('Generate plan'), findsOneWidget);
      expect(find.text('Edit plan'), findsOneWidget);
    });

    testWidgets('MealPlanScreen shows the empty day for a new account', (
      tester,
    ) async {
      final fresh = InMemoryMealPlanRepository(
        recommendationsRepository: InMemoryRecommendationsRepository(),
      );
      final freshBloc = MealPlanBloc(
        getMealPlan: GetMealPlan(fresh),
        generateAiMealPlan: GenerateAiMealPlan(fresh),
        cycleAlternativeMeal: CycleAlternativeMeal(fresh),
        approveMealPlan: ApproveMealPlan(fresh),
        addMealToPlan: AddMealToPlan(fresh),
        repository: fresh,
      )..add(const MealPlanStarted());
      addTearDown(() {
        freshBloc.close();
        fresh.dispose();
      });
      await tester.runAsync(
        () => freshBloc.stream.firstWhere(
          (s) => s.status == MealPlanStatus.success,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<MealPlanBloc>.value(
            value: freshBloc,
            child: const MealPlanScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No meals planned for this day'), findsOneWidget);
      expect(find.text('Generate plan'), findsOneWidget);
    });

    testWidgets('AiPlanGenerateScreen renders Start with you section', (
      tester,
    ) async {
      await tester.pumpWidget(createTestApp(const AiPlanGenerateScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Make room for good food.'), findsOneWidget);
      expect(find.text('Start with you'), findsOneWidget);
      expect(find.text('Generate draft plan'), findsOneWidget);
      expect(find.text('1 day'), findsOneWidget);
    });

    testWidgets('EditMealPlanScreen renders planned meals and their actions', (
      tester,
    ) async {
      await tester.pumpWidget(createTestApp(const EditMealPlanScreen()));
      await tester.pumpAndSettle();

      expect(find.text('A good day ahead.'), findsOneWidget);
      expect(find.text('On your menu'), findsOneWidget);
      expect(find.text('Generate new meal'), findsWidgets);
      // Changes save as they are made; there is no separate save action.
      expect(find.text('Save plan changes'), findsNothing);
    });

    testWidgets(
      'AiPlanGenerateScreen preselects 7 days when initialDurationDays=7',
      (tester) async {
        await tester.pumpWidget(
          createTestApp(const AiPlanGenerateScreen(initialDurationDays: 7)),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getSemantics(find.bySemanticsLabel('Plan duration 7 days')),
          containsSemantics(isSelected: true),
        );
      },
    );
  });
}
