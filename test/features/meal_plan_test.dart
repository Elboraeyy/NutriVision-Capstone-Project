import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/add_meal_to_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/approve_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/cycle_alternative_meal.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/generate_ai_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/get_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/bloc/meal_plan_bloc.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/ai_plan_generate_screen.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/edit_meal_plan_screen.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/meal_plan_screen.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/weekly_meal_plan_screen.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';

void main() {
  group('InMemoryMealPlanRepository', () {
    late SharedPreferencesKeyValueStore store;
    late InMemoryOnboardingRepository onboarding;
    late InMemoryMealPlanRepository repository;

    setUp(() {
      store = SharedPreferencesKeyValueStore();
      onboarding = InMemoryOnboardingRepository(store: store);
      repository = InMemoryMealPlanRepository(
        store: store,
        onboardingRepository: onboarding,
      );
    });

    tearDown(() {
      repository.dispose();
    });

    test('getMealPlanForDate returns personalized active plan', () async {
      final now = DateTime.now();
      final plan = await repository.getMealPlanForDate(now);

      expect(plan.meals.length, 4);
      expect(plan.isToday, isTrue);
      expect(plan.nutrition.calories, greaterThan(0));
      expect(
        plan.nutrition.targetCalories,
        onboarding.effectiveTargets.calories,
      );
      expect(plan.meals.first.title, 'Berry & yogurt oats');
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

        final draft = await repository.generateAiPlan(
          goal: 'Lose weight',
          durationDays: 3,
          availableFoods: ['Chicken breast', 'Chickpeas'],
          mealPattern: '3 meals + 1 snack',
        );

        expect(draft.meals.length, 4);
        expect(draft.nutrition.calories, greaterThan(0));
        expect(draft.statusNote, contains('AI 3-day draft'));
        for (final meal in draft.meals) {
          expect(meal.allergens.toLowerCase(), isNot(contains('dairy')));
          expect(meal.allergens.toLowerCase(), isNot(contains('fish')));
        }
      },
    );

    test('cycleAlternativeMeal cycles to a safe alternative option', () async {
      final initial = await repository.getMealPlanForDate(DateTime.now());
      final alt = await repository.cycleAlternativeMeal(initial.meals.first.id);

      expect(alt.type, initial.meals.first.type);
    });

    test('approvePlan persists plan across reloads', () async {
      final plan = await repository.getMealPlanForDate(DateTime.now());
      await repository.approvePlan(plan);

      final reinitialized = InMemoryMealPlanRepository(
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
      repository = InMemoryMealPlanRepository();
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

    test('emits success when MealPlanStarted is dispatched', () async {
      bloc.add(const MealPlanStarted());

      await expectLater(
        bloc.stream,
        emitsInOrder([
          predicate<MealPlanState>((s) => s.status == MealPlanStatus.loading),
          predicate<MealPlanState>(
            (s) =>
                s.status == MealPlanStatus.success &&
                s.activePlan != null &&
                s.activePlan!.meals.length == 4,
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

    test('loads all 7 days on MealPlanWeekRequested', () async {
      final monday = DateTime(2026, 4, 6);
      bloc.add(MealPlanWeekRequested(monday));

      final loaded = await bloc.stream.firstWhere(
        (s) => !s.isLoadingWeek && s.weekPlans.length == 7,
      );

      expect(loaded.weekPlans.length, 7);
      expect(loaded.activeWeekStart, monday);
    });
  });

  group('Meal Plan Screens Widget Tests', () {
    late InMemoryMealPlanRepository repository;
    late MealPlanBloc bloc;

    setUp(() async {
      repository = InMemoryMealPlanRepository();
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
      await tester.pumpWidget(createTestApp(const MealPlanScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Planned nutrition'), findsOneWidget);
      expect(find.text('Berry & yogurt oats'), findsOneWidget);
      expect(find.text('Chicken & quinoa bowl'), findsOneWidget);
      expect(find.text('Generate plan'), findsOneWidget);
      expect(find.text('Edit plan'), findsOneWidget);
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

    testWidgets('EditMealPlanScreen renders planned meals and save action', (
      tester,
    ) async {
      await tester.pumpWidget(createTestApp(const EditMealPlanScreen()));
      await tester.pumpAndSettle();

      expect(find.text('A good day ahead.'), findsOneWidget);
      expect(find.text('On your menu'), findsOneWidget);
      expect(find.text('Save plan changes'), findsOneWidget);
    });

    testWidgets('WeeklyMealPlanScreen renders 7-day selector and weekly CTA', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createTestApp(const WeeklyMealPlanScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Weekly Meal Plan'), findsOneWidget);
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('Sun'), findsOneWidget);
      expect(find.text('Generate AI plan for week'), findsOneWidget);
      expect(find.text('Edit selected day'), findsOneWidget);
    });

    testWidgets(
      'AiPlanGenerateScreen preselects 7 days when initialDurationDays=7',
      (tester) async {
        await tester.pumpWidget(
          createTestApp(const AiPlanGenerateScreen(initialDurationDays: 7)),
        );
        await tester.pumpAndSettle();

        final sevenDayChip = tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, '7 days'),
        );
        expect(sevenDayChip.selected, isTrue);
      },
    );
  });
}
