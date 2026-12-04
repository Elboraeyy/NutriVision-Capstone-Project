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
import 'package:nutrivision_capstone_project/features/progress/presentation/widgets/progress_widgets.dart';
import 'package:nutrivision_capstone_project/features/progress/data/repositories/in_memory_progress_repository.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/entities/nutrient_comparison.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/entities/progress_snapshot.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/usecases/get_progress_snapshot.dart';
import 'package:nutrivision_capstone_project/features/progress/presentation/bloc/progress_bloc.dart';
import 'package:nutrivision_capstone_project/features/progress/presentation/screens/progress_screen.dart';

// Progress tab (route `progress`). Plan: agents/tests/features/progress.md.

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

LoggedMeal _meal(String id, DateTime at, int kcal) => LoggedMeal(
  id: id,
  name: 'Meal $id',
  category: 'Lunch',
  timeLabel: '1:00 PM',
  servingLabel: '1 serving',
  imageUrl: '',
  nutrition: MealNutrition.fromTotals(
    calories: kcal,
    proteinGrams: 85,
    carbsGrams: 135,
    fatGrams: 40,
  ),
  foods: const [MealFoodItem(name: 'Food', amount: '1')],
  loggedAt: at,
);

/// Progress repository that can fail on demand.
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
  _Harness(this.bloc, this.repository, this.router);

  final ProgressBloc bloc;
  final _ProgressRepository repository;
  final GoRouter router;
}

Future<_Harness> _open(
  WidgetTester tester, {
  bool today = true,
  bool yesterday = false,
  bool fail = false,
  ProgressRange startRange = ProgressRange.today,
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
    final now = DateTime.now();
    if (today) await meals.saveMeal(_meal('today', now, 1240));
    if (yesterday) {
      await meals.saveMeal(
        _meal('yesterday', now.subtract(const Duration(days: 1)), 1800),
      );
    }
    bloc.add(ProgressRangeChanged(startRange));
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });

  final router = GoRouter(
    initialLocation: '/progress',
    routes: [
      GoRoute(
        path: '/progress',
        name: 'progress',
        builder: (_, _) => const ProgressScreen(),
        routes: [
          GoRoute(
            path: 'insights',
            name: 'insights',
            builder: (_, _) => const Scaffold(body: Text('Insights screen')),
          ),
        ],
      ),
      GoRoute(
        path: '/profile',
        builder: (_, _) => const Scaffold(body: Text('Profile screen')),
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
  await _flushUi(tester);
  await _flushUi(tester);
  return _Harness(bloc, repository, router);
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

NutrientComparison _calories(_Harness harness) =>
    harness.bloc.state.snapshot!.comparisons.first;

void main() {
  testWidgets('shows the Figma sections for today', (tester) async {
    final harness = await _open(tester);
    final now = DateTime.now();
    final target = NumberFormat.decimalPattern().format(
      _calories(harness).target,
    );

    expect(find.text('NutriVision'), findsOneWidget);
    expect(find.bySemanticsLabel('Open profile'), findsOneWidget);
    expect(find.text('Your progress.'), findsOneWidget);
    expect(find.text('A little perspective on your day.'), findsOneWidget);
    expect(find.text('Today’s nutrition'), findsOneWidget);
    expect(find.text('Daily'), findsOneWidget);
    expect(
      find.text('${DateFormat('EEEE, MMM d').format(now)} · From logged food'),
      findsOneWidget,
    );
    for (final label in ['Calories', 'Protein', 'Carbohydrates', 'Fat']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('1,240 kcal logged'), findsOneWidget);
    expect(find.text('85 g logged'), findsOneWidget);
    expect(find.text('Target $target kcal'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp('^Calories, 1,240 kcal logged of $target kcal target'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Suggested meals are not included'), findsOne);

    await _scrollTo(tester, find.text('Explore nutrition insights'));
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Day in ${DateFormat('MMMM').format(now)}'), findsOne);
    expect(find.text('${now.day} · Today'), findsOneWidget);
    for (final row in [
      'Calories (kcal)',
      'Protein (g)',
      'Carbs (g)',
      'Fat (g)',
    ]) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    // The compact card pinned at the top shows the same total; this is the
    // weekly card's.
    expect(
      find.descendant(
        of: find.byType(WeeklyProgressCard),
        matching: find.text('1,240 kcal'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Calories \(kcal\)\..*No data for the earlier days'),
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Only today is available; weekly trends'),
      findsOneWidget,
    );
  });

  testWidgets('the week shows earlier logged days', (tester) async {
    await _open(tester, yesterday: true);

    await _scrollTo(tester, find.text('Explore nutrition insights'));
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Calories \(kcal\)\..*1 earlier day logged'),
      ),
      findsOneWidget,
    );
    expect(
      find.text('— No data, not zero. Days fill in as you log meals.'),
      findsOneWidget,
    );
  });

  testWidgets('no meals today says so and shows dashes', (tester) async {
    await _open(tester, today: false);

    expect(find.textContaining('No meals logged yet'), findsOneWidget);
    expect(find.text('0 kcal logged'), findsOneWidget);
    await _scrollTo(tester, find.text('Explore nutrition insights'));
    expect(
      find.bySemanticsLabel(RegExp(r'^Calories \(kcal\)\..*Today no data$')),
      findsOneWidget,
    );
  });

  testWidgets('the avatar opens Profile', (tester) async {
    await _open(tester);

    await tester.tap(find.bySemanticsLabel('Open profile'));
    await _flushUi(tester);

    expect(find.text('Profile screen'), findsOneWidget);
  });

  testWidgets('"Explore nutrition insights" opens Insights', (tester) async {
    await _open(tester);

    await _scrollTo(tester, find.text('Explore nutrition insights'));
    await tester.tap(find.text('Explore nutrition insights'));
    await _flushUi(tester);

    expect(find.text('Insights screen'), findsOneWidget);
  });

  testWidgets('another range from Insights switches back to today', (
    tester,
  ) async {
    final harness = await _open(tester, startRange: ProgressRange.last7Days);
    await _flushUi(tester);

    expect(harness.bloc.state.selectedRange, ProgressRange.today);
    expect(find.text('Today’s nutrition'), findsOneWidget);
  });

  testWidgets('a failed load shows "Try again", which recovers', (
    tester,
  ) async {
    final harness = await _open(tester, fail: true);

    expect(find.text('Couldn’t load your progress'), findsOneWidget);
    expect(find.textContaining('storage offline'), findsNothing);
    harness.repository.fail = false;
    await tester.tap(find.text('Try again'));
    await _flushUi(tester);

    expect(find.text('Today’s nutrition'), findsOneWidget);
  });

  group('no overflow', () {
    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}×${size.height.toInt()} @ $scale', (
          tester,
        ) async {
          await _open(tester, size: size, textScale: scale, yesterday: true);
          expect(tester.takeException(), isNull);
          await _scrollTo(tester, find.text('Explore nutrition insights'));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
