import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/progress/data/repositories/in_memory_progress_repository.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/entities/nutrient_comparison.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/entities/progress_snapshot.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/usecases/get_progress_snapshot.dart';
import 'package:nutrivision_capstone_project/features/progress/presentation/bloc/progress_bloc.dart';
import 'package:nutrivision_capstone_project/features/progress/presentation/screens/insights_screen.dart';

// Insights (route `insights`). Plan: agents/tests/features/insights.md.

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

LoggedMeal _meal(String id, DateTime at) => LoggedMeal(
  id: id,
  name: 'Meal $id',
  category: 'Lunch',
  timeLabel: '1:00 PM',
  servingLabel: '1 serving',
  imageUrl: '',
  nutrition: MealNutrition.fromTotals(
    calories: 1240,
    proteinGrams: 85,
    carbsGrams: 135,
    fatGrams: 40,
  ),
  foods: const [MealFoodItem(name: 'Food', amount: '1')],
  loggedAt: at,
);

class _ProgressRepository extends InMemoryProgressRepository {
  _ProgressRepository({super.mealsRepository, super.onboardingRepository});

  bool fail = false;

  @override
  Future<ProgressSnapshot> getProgress(ProgressRange range) {
    if (fail) throw Exception('storage offline');
    return super.getProgress(range);
  }
}

class _Harness {
  _Harness(this.bloc, this.repository);

  final ProgressBloc bloc;
  final _ProgressRepository repository;
}

Future<_Harness> _open(
  WidgetTester tester, {
  bool fail = false,
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final store = InMemoryKeyValueStore();
  final meals = InMemoryMealsRepository(
    store: store,
    seedDefaultIfEmpty: false,
  );
  final repository = _ProgressRepository(
    mealsRepository: meals,
    onboardingRepository: InMemoryOnboardingRepository(store: store),
  )..fail = fail;
  final bloc = ProgressBloc(
    getProgressSnapshot: GetProgressSnapshot(repository),
    repository: repository,
  );
  addTearDown(() async {
    await bloc.close();
    repository.dispose();
  });
  await tester.runAsync(() async {
    await meals.saveMeal(_meal('today', DateTime.now()));
    bloc.add(const ProgressStarted());
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });

  Widget stub(String text) => Scaffold(body: Text(text));
  final router = GoRouter(
    initialLocation: '/progress',
    routes: [
      GoRoute(
        path: '/progress',
        name: 'progress',
        builder: (_, _) => stub('Progress screen'),
        routes: [
          GoRoute(
            path: 'insights',
            name: 'insights',
            builder: (_, _) => const InsightsScreen(),
          ),
        ],
      ),
      for (final name in ['discover', 'meal-plan', 'home', 'profile'])
        GoRoute(
          path: '/$name',
          name: name,
          builder: (_, _) => stub('$name screen'),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    BlocProvider.value(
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
  router.pushNamed('insights');
  await _flushUi(tester);
  return _Harness(bloc, repository);
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  // The header is fixed above the page (owner request, 2026-12-04): bring
  // the target to the middle of the screen, out from under it.
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: .5),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _choosePeriod(WidgetTester tester, ProgressRange range) async {
  final now = DateTime.now();
  final pill = find.bySemanticsLabel(RegExp(r'^Period, '));
  // The pill scrolls away with the header; bring it back first.
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
  await tester.pumpAndSettle();
  await tester.tap(pill);
  await tester.pumpAndSettle();
  await tester.tap(find.text(InsightsScreen.periodLabel(range, now)).last);
  await tester.pumpAndSettle();
  await _flushUi(tester);
}

NutrientComparison _calories(_Harness harness) =>
    harness.bloc.state.snapshot!.comparisons.first;

void main() {
  test('period labels name the span and the range', () {
    final day = DateTime(2026, 10, 14);
    expect(
      InsightsScreen.periodLabel(ProgressRange.today, day),
      'Oct 14 · Today',
    );
    expect(
      InsightsScreen.periodLabel(ProgressRange.last7Days, day),
      'Oct 8–14 · Last 7 days',
    );
    expect(
      InsightsScreen.periodLabel(ProgressRange.last30Days, day),
      'Sep 15–Oct 14 · Last 30 days',
    );
  });

  testWidgets('shows the Figma sections for today', (tester) async {
    final harness = await _open(tester);
    final now = DateTime.now();
    final fmt = NumberFormat.decimalPattern();
    final calories = _calories(harness);

    expect(find.bySemanticsLabel('Back to Progress'), findsOneWidget);
    expect(find.bySemanticsLabel('Open profile'), findsOneWidget);
    expect(find.text('Nutrition insights.'), findsOneWidget);
    expect(find.text('Small, practical steps. No guesswork.'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Period, ${InsightsScreen.periodLabel(ProgressRange.today, now)}',
      ),
      findsOneWidget,
    );
    expect(find.text('Today vs. your targets'), findsOneWidget);
    expect(find.text(DateFormat('MMM d').format(now)), findsOneWidget);
    expect(find.textContaining('not an average for the week'), findsOne);
    expect(find.text('1,240 kcal logged'), findsOneWidget);
    expect(
      find.text('${fmt.format(calories.remaining)} kcal remaining'),
      findsOneWidget,
    );
    expect(
      find.text('Target ${fmt.format(calories.target)} kcal'),
      findsOneWidget,
    );
    expect(find.textContaining('Filled bars = logged amounts'), findsOne);

    await _scrollTo(tester, find.text('A note on these numbers'));
    expect(find.text('A next-meal idea · Today only'), findsOneWidget);
    expect(
      find.text(harness.bloc.state.snapshot!.suggestion.headline),
      findsOneWidget,
    );
    expect(find.text('Patterns need more time'), findsOneWidget);
    expect(find.textContaining('1 of 7 days logged'), findsOneWidget);
    expect(find.textContaining('Suggested meals aren’t logged'), findsOne);
  });

  testWidgets('the period picker switches to the 7-day average', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _choosePeriod(tester, ProgressRange.last7Days);

    expect(harness.bloc.state.selectedRange, ProgressRange.last7Days);
    expect(find.text('Daily average vs. your targets'), findsOneWidget);
    expect(find.text('1,240 kcal avg / day'), findsOneWidget);
    await _scrollTo(tester, find.text('A note on these numbers'));
    expect(find.text('A next-meal idea · Based on your average'), findsOne);
    expect(
      find.textContaining(
        'Unlogged days and today (until it ends) are excluded',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the suggestion action opens its destination', (tester) async {
    final harness = await _open(tester);
    final suggestion = harness.bloc.state.snapshot!.suggestion;

    await _scrollTo(tester, find.text(suggestion.actionLabel));
    await tester.tap(find.text(suggestion.actionLabel));
    await _flushUi(tester);

    expect(find.text('${suggestion.targetRouteName} screen'), findsOneWidget);
  });

  testWidgets('"Progress" goes back', (tester) async {
    await _open(tester);

    await tester.tap(find.bySemanticsLabel('Back to Progress'));
    await _flushUi(tester);

    expect(find.text('Progress screen'), findsOneWidget);
  });

  testWidgets('a failed load shows "Try again", which recovers', (
    tester,
  ) async {
    final harness = await _open(tester, fail: true);

    expect(find.text('Couldn’t load your insights'), findsOneWidget);
    expect(find.textContaining('storage offline'), findsNothing);
    harness.repository.fail = false;
    await tester.tap(find.text('Try again'));
    await _flushUi(tester);

    expect(find.text('Today vs. your targets'), findsOneWidget);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale);
          expect(tester.takeException(), isNull);
          await _scrollTo(tester, find.text('A note on these numbers'));
          expect(tester.takeException(), isNull);
          await _choosePeriod(tester, ProgressRange.last30Days);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
