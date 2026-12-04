import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/daily_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/add_meal_to_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/approve_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/cycle_alternative_meal.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/generate_ai_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/usecases/get_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/bloc/meal_plan_bloc.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/presentation/screens/ai_plan_generate_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';

// AI Plan Generate (route `ai-plan-generate`).
// Plan: agents/tests/features/ai_plan_generate.md.

/// Meal plan repository whose generation or approval can fail on demand.
class _PlanRepository extends InMemoryMealPlanRepository {
  _PlanRepository()
    : super(recommendationsRepository: InMemoryRecommendationsRepository());

  bool failGenerate = false;
  bool failApprove = false;
  String? lastMealPattern;
  List<String>? lastFoods;
  int? lastDuration;
  DateTime? lastStartDate;
  List<DailyMealPlan>? lastApproved;

  @override
  Future<List<DailyMealPlan>> generateAiPlan({
    required String goal,
    required DateTime startDate,
    required int durationDays,
    required List<String> availableFoods,
    required String mealPattern,
    bool includeAiRecipes = false,
  }) {
    lastMealPattern = mealPattern;
    lastFoods = availableFoods;
    lastDuration = durationDays;
    lastStartDate = startDate;
    if (failGenerate) throw Exception('generator offline');
    return super.generateAiPlan(
      goal: goal,
      startDate: startDate,
      durationDays: durationDays,
      availableFoods: availableFoods,
      mealPattern: mealPattern,
      includeAiRecipes: includeAiRecipes,
    );
  }

  @override
  Future<void> approvePlan(List<DailyMealPlan> days) {
    if (failApprove) throw Exception('storage offline');
    lastApproved = days;
    return super.approvePlan(days);
  }
}

class _Harness {
  _Harness(this.repository, this.bloc, this.router);

  final _PlanRepository repository;
  final MealPlanBloc bloc;
  final GoRouter router;
}

Future<void> _flush(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Lets the toast and scroll animations finish so no timers stay pending.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(finder);
}

Future<_Harness> _open(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
  int initialDays = 1,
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

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        name: 'home',
        builder: (_, _) => const Scaffold(body: Text('Plan home')),
      ),
      GoRoute(
        path: '/generate',
        name: 'ai-plan-generate',
        builder: (_, _) =>
            AiPlanGenerateScreen(initialDurationDays: initialDays),
      ),
      GoRoute(
        path: '/recipe-search',
        name: 'recipe-search',
        builder: (_, state) => Scaffold(
          body: Text(
            'Search replace=${state.uri.queryParameters['replaceMealId']} '
            'draft=${state.uri.queryParameters['isDraft']}',
          ),
        ),
      ),
      GoRoute(
        path: '/recipe',
        name: 'recipe-details',
        builder: (_, state) =>
            Scaffold(body: Text('Recipe ${state.uri.queryParameters['id']}')),
      ),
      GoRoute(
        path: '/meal-details',
        name: 'meal-details',
        builder: (_, state) {
          final extra = state.extra;
          return Scaffold(
            body: Text(
              'Details mode=${state.uri.queryParameters['mode']} '
              'meal=${extra is LoggedMeal ? '${extra.name}/${extra.isEaten}' : '-'}',
            ),
          );
        },
      ),
      GoRoute(
        path: '/profile/preferences',
        name: 'profile-preferences',
        builder: (_, _) => const Scaffold(body: Text('Preferences')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    BlocProvider<MealPlanBloc>.value(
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
  router.pushNamed('ai-plan-generate');
  await _flush(tester);
  return _Harness(repository, bloc, router);
}

Future<void> _generate(WidgetTester tester) async {
  await _tapVisible(tester, find.text('Generate draft plan'));
  await _flush(tester);
  await _flush(tester);
}

void main() {
  testWidgets('shows the draft inputs, allergy card and generate action', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('Make room for good food.'), findsOneWidget);
    expect(find.text('Build a plan, preview it, then edit'), findsOneWidget);
    expect(find.text('Start with you'), findsOneWidget);
    expect(find.text('Draft inputs'), findsOneWidget);
    for (final label in [
      'Your goal',
      'Start date',
      'Plan duration',
      'Meals per day',
      'Dietary preferences',
      'Available foods',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('1 day'), findsOneWidget);
    expect(find.text('3 days'), findsOneWidget);
    expect(find.text('7 days'), findsOneWidget);
    expect(find.text('4 · Breakfast, lunch, dinner + snack'), findsOneWidget);
    expect(find.text('Add available foods'), findsOneWidget);
    for (final food in ['Oats', 'Berries', 'Salmon']) {
      expect(find.text(food), findsOneWidget);
    }
    expect(find.text('Allergies'), findsOneWidget);
    expect(find.text('No allergies saved'), findsOneWidget);
    expect(find.text('Generate draft plan'), findsOneWidget);

    // The draft sections wait for a generated draft.
    expect(find.text('Make it your own'), findsNothing);
    expect(find.text('Approve & save plan'), findsNothing);
  });

  testWidgets('start date opens a calendar and the picked date is used', (
    tester,
  ) async {
    final harness = await _open(tester, initialDays: 3);
    final today = DateUtils.dateOnly(DateTime.now());
    // The 15th of next month is always selectable and inside the range.
    final target = DateTime(today.year, today.month + 1, 15);

    final field = find.bySemanticsLabel(RegExp(r'^Start date, '));
    expect(
      tester.getSemantics(field),
      containsSemantics(isButton: true, hasTapAction: true),
    );
    expect(
      find.text(DateFormat('EEEE, MMM d, y').format(today)),
      findsOneWidget,
    );

    await _tapVisible(tester, field);
    await tester.pumpAndSettle();
    expect(find.text('Plan start date'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(
      find.text(DateFormat('EEEE, MMM d, y').format(target)),
      findsOneWidget,
    );

    await _generate(tester);
    expect(harness.repository.lastStartDate, target);
    final days = harness.bloc.state.draftDays;
    expect(days, hasLength(3));
    for (var i = 0; i < days.length; i++) {
      expect(days[i].date, DateTime(target.year, target.month, 15 + i));
    }
    expect(find.text(DateFormat('EEE, MMM d').format(target)), findsOneWidget);
    await _settleToasts(tester);
  });

  testWidgets('duration pills expose and change the selected state', (
    tester,
  ) async {
    final harness = await _open(tester, initialDays: 7);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Plan duration 7 days')),
      containsSemantics(isSelected: true, isButton: true),
    );

    await _tapVisible(tester, find.text('3 days'));
    await tester.pump();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Plan duration 3 days')),
      containsSemantics(isSelected: true),
    );

    await _generate(tester);
    expect(harness.repository.lastDuration, 3);
    expect(harness.bloc.state.draftDays, hasLength(3));
    expect(
      find.textContaining('Showing day 1 of your 3-day draft.'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp(r'^Day \d of 3, ')), findsNWidgets(3));
    await _settleToasts(tester);
  });

  testWidgets('each generated day can be reviewed with its own meals', (
    tester,
  ) async {
    final harness = await _open(tester, initialDays: 7);
    await _generate(tester);
    await _settleToasts(tester);

    final days = harness.bloc.state.draftDays;
    expect(days, hasLength(7));
    // Consecutive dates, and every meal id is unique across the draft.
    for (var i = 1; i < days.length; i++) {
      final expected = DateTime(
        days[0].date.year,
        days[0].date.month,
        days[0].date.day + i,
      );
      expect(days[i].date, expected);
    }
    final ids = [for (final d in days) ...d.meals.map((m) => m.id)];
    expect(ids.toSet(), hasLength(ids.length));

    await _tapVisible(tester, find.bySemanticsLabel(RegExp(r'^Day 3 of 7, ')));
    await tester.pump();
    expect(harness.bloc.state.selectedDraftDayIndex, 2);
    expect(
      find.textContaining('Showing day 3 of your 7-day draft.'),
      findsOneWidget,
    );
    expect(find.text('Day 3 totals'), findsOneWidget);
    expect(
      find.text(DateFormat('EEE, MMM d').format(days[2].date)),
      findsOneWidget,
    );
    for (final meal in days[2].meals) {
      expect(find.text(meal.title), findsWidgets);
    }
    final kcal = days[2].meals.fold<int>(0, (sum, m) => sum + m.calories);
    expect(days[2].nutrition.calories, kcal);
  });

  testWidgets('swapping a meal changes only that day of the draft', (
    tester,
  ) async {
    final harness = await _open(tester, initialDays: 3);
    await _generate(tester);
    await _settleToasts(tester);

    await _tapVisible(tester, find.bySemanticsLabel(RegExp(r'^Day 2 of 3, ')));
    await tester.pump();
    final before = harness.bloc.state.draftDays;
    final targetId = before[1].meals[1].id;

    await _tapVisible(tester, find.text('Generate new meal').at(1));
    await _flush(tester);

    final after = harness.bloc.state.draftDays;
    expect(after[0].meals, before[0].meals);
    expect(after[2].meals, before[2].meals);
    expect(after[1].meals[0], before[1].meals[0]);
    expect(after[1].meals[1].id, targetId);
    final kcal = after[1].meals.fold<int>(0, (sum, m) => sum + m.calories);
    expect(after[1].nutrition.calories, kcal);
    await _settleToasts(tester);
  });

  testWidgets('approving a multi-day draft saves every day', (tester) async {
    final harness = await _open(tester, initialDays: 3);
    await _generate(tester);
    await _settleToasts(tester);
    final days = harness.bloc.state.draftDays;

    await _tapVisible(tester, find.text('Approve & save plan'));
    await _flush(tester);
    await _flush(tester);

    expect(harness.repository.lastApproved, hasLength(3));
    expect(find.text('All 3 days saved to your Meal Plan.'), findsOneWidget);
    for (final day in days) {
      final saved = await tester.runAsync(
        () => harness.repository.getMealPlanForDate(day.date),
      );
      expect(
        saved!.meals.map((m) => m.title).toList(),
        day.meals.map((m) => m.title).toList(),
      );
      expect(saved.statusNote, contains('Approved'));
    }
    await _settleToasts(tester);
  });

  testWidgets('foods can be added and removed and are sent to generation', (
    tester,
  ) async {
    final harness = await _open(tester);

    await tester.runAsync(
      () => Scrollable.ensureVisible(
        tester.element(find.byType(TextField)),
        alignment: 0.5,
      ),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Spinach');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Spinach'), findsOneWidget);

    await _tapVisible(tester, find.text('Berries'));
    await tester.pump();
    expect(find.text('Berries'), findsNothing);

    await _generate(tester);
    expect(harness.repository.lastFoods, ['Oats', 'Salmon', 'Spinach']);
    await _settleToasts(tester);
  });

  testWidgets('meals per day picker changes the generated meal count', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _tapVisible(
      tester,
      find.text('4 · Breakfast, lunch, dinner + snack'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Meals per day'), findsNWidgets(2));
    await tester.tap(find.text('3 · Breakfast, lunch, dinner'));
    await tester.pumpAndSettle();
    expect(find.text('3 · Breakfast, lunch, dinner'), findsOneWidget);

    await _generate(tester);
    expect(harness.repository.lastMealPattern, '3 meals');
    expect(harness.bloc.state.draftPlan!.meals.length, 3);
    expect(find.text('Generate new meal'), findsNWidgets(3));
    await _settleToasts(tester);
  });

  testWidgets('goal picker updates the goal field', (tester) async {
    await _open(tester);

    await _tapVisible(tester, find.bySemanticsLabel(RegExp(r'^Your goal, ')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build muscle'));
    await tester.pumpAndSettle();

    expect(find.text('Build muscle'), findsOneWidget);
  });

  testWidgets('generating shows the draft, totals and approve action', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _generate(tester);

    final draft = harness.bloc.state.draftPlan!;
    // No AI context here, so the plan is from saved recipes and the toast
    // says how to add AI recipes (owner report, 2026-12-04).
    expect(find.text(AiPlanGenerateScreen.aiOffMessage), findsOne);
    expect(find.text('Make it your own'), findsOneWidget);
    expect(
      find.textContaining('Generated draft · Review meals'),
      findsOneWidget,
    );
    for (final meal in draft.meals) {
      expect(find.text(meal.title), findsOneWidget);
    }
    expect(find.text('Generate new meal'), findsNWidgets(draft.meals.length));
    expect(
      find.text('Replace from Discover'),
      findsNWidgets(draft.meals.length),
    );
    expect(find.text('Draft daily totals'), findsOneWidget);
    expect(find.text('Review ingredients before saving.'), findsOneWidget);
    expect(find.text('Approve & save plan'), findsOneWidget);
    expect(find.text('Generate new draft'), findsOneWidget);
    await _settleToasts(tester);
  });

  testWidgets('a failed generation shows an error and no draft', (
    tester,
  ) async {
    final harness = await _open(tester);
    harness.repository.failGenerate = true;

    await _generate(tester);

    expect(find.text('Couldn’t generate a draft plan. Try again.'), findsOne);
    expect(find.textContaining('generator offline'), findsNothing);
    expect(find.text('Make it your own'), findsNothing);
    expect(find.text('Generate draft plan'), findsOneWidget);
    await _settleToasts(tester);
  });

  testWidgets('generate new meal swaps a draft meal without a toast', (
    tester,
  ) async {
    final harness = await _open(tester);
    await _generate(tester);
    await _settleToasts(tester);

    await _tapVisible(tester, find.text('Generate new meal').first);
    await _flush(tester);

    // The in-memory pool may cycle back to the same meal, so assert the
    // completed swap and the rendered result rather than a new id.
    expect(harness.bloc.state.isCyclingMeal, isFalse);
    final after = harness.bloc.state.draftPlan!.meals.first;
    // A swap can land on a recipe the day already has (the sample catalog
    // is tiny), so only require that the result is shown.
    expect(find.text(after.title), findsWidgets);
    expect(find.text('Generating…'), findsNothing);
    expect(find.textContaining('Swapped'), findsNothing);
    await _settleToasts(tester);
  });

  testWidgets('replace from Discover opens recipe search for the draft meal', (
    tester,
  ) async {
    final harness = await _open(tester);
    await _generate(tester);
    await _settleToasts(tester);

    final firstId = harness.bloc.state.draftPlan!.meals.first.id;
    await _tapVisible(tester, find.text('Replace from Discover').first);
    await _flush(tester);

    expect(find.text('Search replace=$firstId draft=true'), findsOneWidget);
  });

  testWidgets('tapping a draft meal opens its details and back keeps the '
      'draft', (tester) async {
    final harness = await _open(tester, initialDays: 3);
    await _generate(tester);
    await _settleToasts(tester);

    await _tapVisible(tester, find.bySemanticsLabel(RegExp(r'^Day 2 of 3, ')));
    await tester.pump();
    final draftBefore = harness.bloc.state.draftDays;
    final day = draftBefore[1];

    var recipeMeals = 0;
    var plannedMeals = 0;
    for (final meal in day.meals) {
      await _tapVisible(
        tester,
        find.bySemanticsLabel(
          RegExp(', ${RegExp.escape(meal.title)}, .*Open meal details'),
        ),
      );
      await _flush(tester);
      final recipeId = meal.recipeId;
      if (recipeId != null && recipeId.isNotEmpty) {
        expect(find.text('Recipe $recipeId'), findsOneWidget);
        recipeMeals++;
      } else {
        plannedMeals++;
        expect(
          find.text('Details mode=planned meal=${meal.title}/false'),
          findsOneWidget,
        );
      }

      harness.router.pop();
      await _flush(tester);
      await _settleToasts(tester);
      expect(find.byType(AiPlanGenerateScreen), findsOneWidget);
      expect(harness.bloc.state.draftDays, draftBefore);
      expect(harness.bloc.state.selectedDraftDayIndex, 1);
    }
    // Every draft meal is a catalog recipe: none is made up.
    expect(recipeMeals, greaterThan(0));
    expect(plannedMeals, 0);
  });

  testWidgets('approving saves, confirms and returns', (tester) async {
    final harness = await _open(tester);
    await _generate(tester);
    await _settleToasts(tester);

    await _tapVisible(tester, find.text('Approve & save plan'));
    await _flush(tester);
    await _flush(tester);

    expect(find.text('Plan saved to your Meal Plan.'), findsOneWidget);
    expect(find.text('Plan home'), findsOneWidget);
    expect(find.byType(AiPlanGenerateScreen), findsNothing);
    expect(harness.bloc.state.draftPlan, isNull);
    await _settleToasts(tester);
  });

  testWidgets('a failed approval keeps the draft and shows an error', (
    tester,
  ) async {
    final harness = await _open(tester);
    await _generate(tester);
    await _settleToasts(tester);
    harness.repository.failApprove = true;

    await _tapVisible(tester, find.text('Approve & save plan'));
    await _flush(tester);
    await _flush(tester);

    expect(find.text('Couldn’t save your plan. Try again.'), findsOneWidget);
    expect(find.textContaining('storage offline'), findsNothing);
    expect(find.byType(AiPlanGenerateScreen), findsOneWidget);
    expect(harness.bloc.state.draftPlan, isNotNull);
    expect(find.text('Approve & save plan'), findsOneWidget);
    await _settleToasts(tester);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale, initialDays: 7);
          expect(tester.takeException(), isNull);

          await _generate(tester);
          expect(find.text('Approve & save plan'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await _settleToasts(tester);
        });
      }
    }
  });
}
