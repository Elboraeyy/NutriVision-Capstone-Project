import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/daily_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/plan_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/add_meal_to_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/approve_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/cycle_alternative_meal.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/generate_ai_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/get_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/bloc/meal_plan_bloc.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/meal_plan_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';

import 'fakes/meal_plan_fixtures.dart';

// Meal Plan tab (route `meal-plan`). Plan: agents/tests/features/meal_plan.md.

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Scrolls [finder] to the middle of the viewport, clear of the overlaid
/// header and navigation, then taps it.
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

/// Meal plan repository whose plans for [emptyDay] have no meals.
class _MealPlanRepository extends InMemoryMealPlanRepository {
  _MealPlanRepository({this.emptyDay, super.mealsRepository})
    : super(recommendationsRepository: InMemoryRecommendationsRepository());

  final DateTime? emptyDay;

  @override
  Future<DailyMealPlan> getMealPlanForDate(DateTime date) async {
    final plan = await super.getMealPlanForDate(date);
    final empty = emptyDay;
    if (empty == null || !DateUtils.isSameDay(date, empty)) return plan;
    final n = plan.nutrition;
    return plan.copyWith(
      meals: const [],
      statusNote: '',
      nutrition: PlanNutrition.fromMeals(
        const [],
        targetCalories: n.targetCalories,
        targetProteinGrams: n.targetProteinGrams,
        targetCarbsGrams: n.targetCarbsGrams,
        targetFatGrams: n.targetFatGrams,
      ),
    );
  }
}

/// Meals repository whose next [failuresLeft] saves throw.
class _FlakyMealsRepository extends InMemoryMealsRepository {
  _FlakyMealsRepository({this.failuresLeft = 0})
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

  int deleteAttempts = 0;

  /// When set, deletes wait for it, keeping an unlog "in flight".
  Completer<void>? deleteGate;

  @override
  Future<void> deleteMeal(String id) async {
    deleteAttempts++;
    final pending = deleteGate;
    if (pending != null) await pending.future;
    return super.deleteMeal(id);
  }
}

Future<({MealPlanBloc plan, MealsBloc meals})> _openMealPlan(
  WidgetTester tester, {
  _FlakyMealsRepository? mealsRepository,
  DateTime? emptyDay,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final meals = mealsRepository ?? _FlakyMealsRepository();
  // The plan reads the diary, so logged meals show as logged.
  final planRepository = _MealPlanRepository(
    emptyDay: emptyDay,
    mealsRepository: meals,
  );
  final planBloc = MealPlanBloc(
    getMealPlan: GetMealPlan(planRepository),
    generateAiMealPlan: GenerateAiMealPlan(planRepository),
    cycleAlternativeMeal: CycleAlternativeMeal(planRepository),
    approveMealPlan: ApproveMealPlan(planRepository),
    addMealToPlan: AddMealToPlan(planRepository),
    repository: planRepository,
  );
  final mealsBloc = MealsBloc(
    getRecentMeals: GetRecentMeals(meals),
    saveMeal: SaveMeal(meals),
    deleteMeal: DeleteMeal(meals),
    mealsRepository: meals,
  );
  addTearDown(() async {
    await planBloc.close();
    await mealsBloc.close();
    planRepository.dispose();
  });
  await tester.runAsync(() async {
    // Today shows a plan the user made; a day nobody planned is empty.
    await approveCatalogDay(planRepository, DateTime.now());
    planBloc.add(const MealPlanStarted());
    mealsBloc.add(const MealsStarted());
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });

  final router = GoRouter(
    initialLocation: '/meal-plan',
    routes: [
      GoRoute(
        path: '/meal-plan',
        name: 'meal-plan',
        builder: (_, _) => const MealPlanScreen(),
      ),
      for (final name in ['ai-plan-generate', 'edit-meal-plan'])
        GoRoute(
          path: '/stub/$name',
          name: name,
          builder: (_, _) => Text('route:$name'),
        ),
      GoRoute(
        path: '/stub/meal-details',
        name: 'meal-details',
        builder: (_, state) {
          final extra = state.extra;
          return Text(
            'route:meal-details '
            'id=${state.uri.queryParameters['id']} '
            'mode=${state.uri.queryParameters['mode']} '
            'extra=${extra is LoggedMeal ? '${extra.name}/${extra.isEaten}' : '-'}',
          );
        },
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: planBloc),
        BlocProvider.value(value: mealsBloc),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await _flushUi(tester);
  return (plan: planBloc, meals: mealsBloc);
}

String _dayTitle(DateTime date) => DateFormat('EEEE, MMM d').format(date);

void main() {
  testWidgets('shows the Figma sections for today’s plan', (tester) async {
    await _openMealPlan(tester);
    final today = DateTime.now();

    expect(find.text('NutriVision'), findsOneWidget);
    expect(find.text('Your week, well planned.'), findsOneWidget);
    expect(find.text('A little planning. More room to enjoy.'), findsOneWidget);
    // Date switcher and day header follow the same selected date.
    expect(find.text(_dayTitle(today)), findsNWidgets(2));
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Generate plan'), findsOneWidget);
    // One line tells a new user how the plan relates to the Food Diary.
    expect(find.textContaining('Tick a meal when you eat it'), findsOneWidget);
    expect(find.text('Planned nutrition'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^kcal / [\d,]+ target$')), findsOne);
    expect(find.text('Protein'), findsOneWidget);
    expect(find.text('Edit plan'), findsOneWidget);
    expect(find.textContaining(RegExp(r'planned meals')), findsOneWidget);
    expect(find.text('Greek yogurt & berry parfait'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^Est\. \d+ kcal$')), findsWidgets);
    // Each meal has a check action instead of a "Log meal" button.
    expect(find.text('Log meal'), findsNothing);
    expect(
      find.bySemanticsLabel('Mark Greek yogurt & berry parfait as eaten'),
      findsOneWidget,
    );
    // Not eaten yet: an empty circle, no check (owner request, 2026-12-03).
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    // The Weekly Meal Plan entry point was removed.
    expect(find.text('Weekly Meal Plan'), findsNothing);
    // Removed to match Figma.
    expect(find.text('Daily estimate'), findsNothing);
    expect(find.textContaining('Tap "Log meal"'), findsNothing);
  });

  testWidgets('tapping the date opens a calendar that changes the day', (
    tester,
  ) async {
    final blocs = await _openMealPlan(tester);
    final today = DateUtils.dateOnly(DateTime.now());
    final target = DateTime(today.year, today.month + 1, 15);

    final dateButton = find.bySemanticsLabel(RegExp(r'Choose a date$'));
    expect(
      tester.getSemantics(dateButton),
      containsSemantics(isButton: true, hasTapAction: true),
    );
    await tester.tap(dateButton);
    await tester.pumpAndSettle();
    expect(find.text('Choose a day'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await _flushUi(tester);

    expect(blocs.plan.state.selectedDate, target);
    expect(blocs.plan.state.activePlan!.date, target);
    expect(find.text(_dayTitle(target)), findsNWidgets(2));
    expect(find.text('Today'), findsNothing);
  });

  testWidgets('cancelling the calendar keeps the day', (tester) async {
    final blocs = await _openMealPlan(tester);
    final before = blocs.plan.state.selectedDate;

    await tester.tap(find.bySemanticsLabel(RegExp(r'Choose a date$')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(blocs.plan.state.selectedDate, before);
  });

  testWidgets('the day arrows move the plan to the next and previous day', (
    tester,
  ) async {
    await _openMealPlan(tester);
    final today = DateUtils.dateOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));

    await tester.tap(find.bySemanticsLabel('Next day'));
    await _flushUi(tester);
    expect(find.text(_dayTitle(tomorrow)), findsNWidgets(2));
    expect(find.text('Today'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Previous day'));
    await _flushUi(tester);
    expect(find.text(_dayTitle(today)), findsNWidgets(2));
  });

  testWidgets('a day without meals shows the empty state', (tester) async {
    final tomorrow = DateUtils.dateOnly(
      DateTime.now(),
    ).add(const Duration(days: 1));
    await _openMealPlan(tester, emptyDay: tomorrow);

    await tester.tap(find.bySemanticsLabel('Next day'));
    await _flushUi(tester);

    expect(find.text('No meals planned for this day'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Mark .* as eaten$')), findsNothing);
    expect(find.text('Generate plan'), findsOneWidget);
  });

  for (final (label, route) in [
    ('Generate plan', 'ai-plan-generate'),
    ('Edit plan', 'edit-meal-plan'),
  ]) {
    testWidgets('$label opens $route', (tester) async {
      await _openMealPlan(tester);

      await _tapVisible(tester, find.text(label));
      await _flushUi(tester);

      expect(find.text('route:$route'), findsOneWidget);
    });
  }

  testWidgets('an unlogged meal opens a read-only planned Meal Details', (
    tester,
  ) async {
    await _openMealPlan(tester);

    await _tapVisible(tester, find.text('Mediterranean lentil & rice bowl'));
    await _flushUi(tester);

    expect(
      find.text(
        'route:meal-details id=null mode=planned '
        'extra=Mediterranean lentil & rice bowl/false',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a logged meal opens its diary entry in Meal Details', (
    tester,
  ) async {
    final blocs = await _openMealPlan(tester);
    await _tapVisible(
      tester,
      find.bySemanticsLabel('Mark Greek yogurt & berry parfait as eaten'),
    );
    await _flushUi(tester);
    await _dismissToasts(tester);
    final entry = blocs.meals.state.meals.single;

    await _tapVisible(tester, find.text('Greek yogurt & berry parfait'));
    await _flushUi(tester);

    expect(
      find.text('route:meal-details id=${entry.id} mode=null extra=-'),
      findsOneWidget,
    );
  });

  testWidgets('the check toggles: a second tap removes the log', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository();
    final blocs = await _openMealPlan(tester, mealsRepository: repository);

    await _tapVisible(
      tester,
      find.bySemanticsLabel('Mark Greek yogurt & berry parfait as eaten'),
    );
    await _flushUi(tester);
    await _dismissToasts(tester);

    final logged = find.bySemanticsLabel(
      'Greek yogurt & berry parfait logged as eaten',
    );
    expect(logged, findsOneWidget);
    expect(
      tester.getSemantics(logged),
      containsSemantics(hasTapAction: true, isChecked: true),
    );
    expect(blocs.plan.state.activePlan!.meals.where((m) => m.isLogged), [
      isA<Object>(),
    ]);

    await _tapVisible(tester, logged);
    await _flushUi(tester);

    expect(repository.saveAttempts, 1);
    expect(blocs.meals.state.meals, isEmpty);
    expect(
      find.text('Removed "Greek yogurt & berry parfait" from your diary.'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Mark Greek yogurt & berry parfait as eaten'),
      findsOne,
    );
    expect(blocs.plan.state.activePlan!.meals.any((m) => m.isLogged), isFalse);
    await _dismissToasts(tester);

    // And it can be logged again.
    await _tapVisible(
      tester,
      find.bySemanticsLabel('Mark Greek yogurt & berry parfait as eaten'),
    );
    await _flushUi(tester);
    expect(repository.saveAttempts, 2);
    expect(blocs.meals.state.meals, hasLength(1));
    expect(logged, findsOneWidget);
    await _dismissToasts(tester);
  });

  testWidgets('every check is disabled while an unlog is in flight', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository();
    final blocs = await _openMealPlan(tester, mealsRepository: repository);
    await _tapVisible(
      tester,
      find.bySemanticsLabel('Mark Greek yogurt & berry parfait as eaten'),
    );
    await _flushUi(tester);
    await _dismissToasts(tester);

    final gate = repository.deleteGate = Completer<void>();
    final logged = find.bySemanticsLabel(
      'Greek yogurt & berry parfait logged as eaten',
    );
    await _tapVisible(tester, logged);
    await tester.pump();
    expect(
      tester.getSemantics(logged),
      isNot(containsSemantics(hasTapAction: true)),
    );
    await tester.tap(logged, warnIfMissed: false);
    await tester.pump();
    expect(repository.deleteAttempts, 1);

    gate.complete();
    await _flushUi(tester);
    expect(blocs.meals.state.meals, isEmpty);
    expect(repository.deleteAttempts, 1);
    await _dismissToasts(tester);
  });

  testWidgets('Log meal reports success only after the save, once', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository()..gate = Completer<void>();
    final blocs = await _openMealPlan(tester, mealsRepository: repository);
    final log = find.bySemanticsLabel(
      'Mark Greek yogurt & berry parfait as eaten',
    );

    await _tapVisible(tester, log);
    await tester.pump();
    // In flight: no success yet, and every Log meal action is disabled.
    expect(find.textContaining('Logged "'), findsNothing);
    await tester.tap(log, warnIfMissed: false);
    await tester.pump();
    expect(repository.saveAttempts, 1);

    repository.gate!.complete();
    await _flushUi(tester);

    expect(repository.saveAttempts, 1);
    expect(blocs.meals.state.meals, hasLength(1));
    expect(blocs.meals.state.meals.single.plannedMealId, isNotNull);
    expect(
      find.text('Logged "Greek yogurt & berry parfait" from your plan.'),
      findsOneWidget,
    );
    await _dismissToasts(tester);
  });

  testWidgets('a failed Log meal shows an error and allows a retry', (
    tester,
  ) async {
    final repository = _FlakyMealsRepository(failuresLeft: 1);
    final blocs = await _openMealPlan(tester, mealsRepository: repository);
    final log = find.bySemanticsLabel(
      'Mark Greek yogurt & berry parfait as eaten',
    );

    await _tapVisible(tester, log);
    await _flushUi(tester);
    expect(
      find.text('Couldn’t log "Greek yogurt & berry parfait". Try again.'),
      findsOne,
    );
    expect(find.textContaining('from your plan'), findsNothing);
    expect(blocs.meals.state.meals, isEmpty);
    await _dismissToasts(tester);

    await _tapVisible(tester, log);
    await _flushUi(tester);
    expect(repository.saveAttempts, 2);
    expect(blocs.meals.state.meals, hasLength(1));
    expect(
      find.text('Logged "Greek yogurt & berry parfait" from your plan.'),
      findsOneWidget,
    );
    await _dismissToasts(tester);
  });
}
