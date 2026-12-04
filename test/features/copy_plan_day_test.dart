import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/core/utils/calendar_days.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/add_meal_to_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/approve_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/copy_meal_plan_day.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/cycle_alternative_meal.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/generate_ai_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/get_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/bloc/meal_plan_bloc.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/meal_plan_screen.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';

import 'fakes/meal_plan_fixtures.dart';

// Copy a planned day to the next days (audit improvement, 2026-12-03).
// Plan: agents/tests/features/meal_plan.md.
void main() {
  late InMemoryMealPlanRepository repository;
  final today = CalendarDays.dateOnly(DateTime.now());

  setUp(() async {
    repository = InMemoryMealPlanRepository(
      recommendationsRepository: InMemoryRecommendationsRepository(),
    );
    await approveCatalogDay(repository, today);
  });

  tearDown(() => repository.dispose());

  MealPlanBloc newBloc() => MealPlanBloc(
    getMealPlan: GetMealPlan(repository),
    generateAiMealPlan: GenerateAiMealPlan(repository),
    cycleAlternativeMeal: CycleAlternativeMeal(repository),
    approveMealPlan: ApproveMealPlan(repository),
    addMealToPlan: AddMealToPlan(repository),
    copyMealPlanDay: CopyMealPlanDay(repository),
    repository: repository,
  );

  test('copying a day plans the same meals on each target day', () async {
    final source = await repository.getMealPlanForDate(today);
    final targets = [CalendarDays.add(today, 1), CalendarDays.add(today, 2)];

    await CopyMealPlanDay(repository)(today, targets);

    for (final date in targets) {
      final copy = await repository.getMealPlanForDate(date);
      expect(copy.meals.map((m) => m.title), source.meals.map((m) => m.title));
      expect(
        copy.meals.map((m) => m.recipeId),
        source.meals.map((m) => m.recipeId),
      );
      // Each copy has its own ids, so logging one day never ticks another.
      expect(
        copy.meals
            .map((m) => m.id)
            .toSet()
            .intersection(source.meals.map((m) => m.id).toSet()),
        isEmpty,
      );
      expect(copy.meals.any((m) => m.isLogged), isFalse);
    }
    final ids = [
      for (final date in targets)
        ...(await repository.getMealPlanForDate(date)).meals.map((m) => m.id),
    ];
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('an empty day cannot be copied', () async {
    await expectLater(
      CopyMealPlanDay(repository)(CalendarDays.add(today, 5), [
        CalendarDays.add(today, 6),
      ]),
      throwsStateError,
    );
  });

  test('the bloc copies to the next days and confirms', () async {
    final bloc = newBloc();
    addTearDown(bloc.close);
    bloc.add(const MealPlanStarted());
    await bloc.stream.firstWhere((s) => s.status == MealPlanStatus.success);

    bloc.add(MealPlanDayCopied(from: today, days: 3));
    final done = await bloc.stream.firstWhere((s) => s.feedbackMessage != null);

    expect(done.feedbackMessage, 'Copied to the next 3 days.');
    final third = await repository.getMealPlanForDate(
      CalendarDays.add(today, 3),
    );
    expect(third.meals, isNotEmpty);
    final fourth = await repository.getMealPlanForDate(
      CalendarDays.add(today, 4),
    );
    expect(fourth.meals, isEmpty);
  });

  testWidgets('Copy this day offers the next days and copies to tomorrow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bloc = newBloc();
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider.value(value: bloc, child: const MealPlanScreen()),
      ),
    );
    await tester.runAsync(() async {
      bloc.add(const MealPlanStarted());
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump(const Duration(milliseconds: 500));

    final copy = find.byTooltip('Copy this day');
    await tester.runAsync(
      () => Scrollable.ensureVisible(tester.element(copy), alignment: .5),
    );
    await tester.pump();
    await tester.tap(copy);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Tomorrow'), findsOneWidget);
    expect(find.text('Next 3 days'), findsOneWidget);
    expect(find.text('Next 7 days'), findsOneWidget);

    await tester.tap(find.text('Tomorrow'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Copied to tomorrow.'), findsOneWidget);
    final tomorrow = await tester.runAsync(
      () => repository.getMealPlanForDate(CalendarDays.add(today, 1)),
    );
    expect(tomorrow!.meals, isNotEmpty);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('an empty day has nothing to copy', (tester) async {
    final empty = CalendarDays.add(today, 9);
    final bloc = newBloc();
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider.value(value: bloc, child: const MealPlanScreen()),
      ),
    );
    await tester.runAsync(() async {
      bloc.add(MealPlanStarted(empty));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byTooltip('Copy this day'), findsNothing);
  });
}
