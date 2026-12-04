import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/progress/data/repositories/in_memory_progress_repository.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/entities/nutrient_comparison.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/entities/progress_snapshot.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/repositories/progress_repository.dart';
import 'package:nutrivision_capstone_project/features/progress/domain/usecases/get_progress_snapshot.dart';
import 'package:nutrivision_capstone_project/features/progress/presentation/bloc/progress_bloc.dart';
import 'package:nutrivision_capstone_project/features/progress/presentation/screens/insights_screen.dart';
import 'package:nutrivision_capstone_project/features/progress/presentation/screens/progress_screen.dart';

class _FailingProgressRepository implements ProgressRepository {
  @override
  Stream<void> get changes => const Stream<void>.empty();

  @override
  Future<ProgressSnapshot> getProgress(ProgressRange range) async {
    throw Exception('Network unavailable');
  }
}

LoggedMeal _mealAt(
  DateTime dt, {
  required String id,
  required int cal,
  required int p,
  required int c,
  required int f,
}) {
  return LoggedMeal(
    id: id,
    name: 'Test meal $id',
    category: 'Lunch',
    timeLabel: '1:00 PM',
    servingLabel: '1 serving',
    imageUrl: '',
    nutrition: MealNutrition.fromTotals(
      calories: cal,
      proteinGrams: p,
      carbsGrams: c,
      fatGrams: f,
    ),
    foods: const [MealFoodItem(name: 'Grilled chicken', amount: '150')],
    loggedAt: dt,
  );
}

Future<InMemoryProgressRepository> _seededProgressRepo() async {
  final store = InMemoryKeyValueStore();
  final onboarding = InMemoryOnboardingRepository(store: store);
  await onboarding.complete(
    const OnboardingProfile(goal: 'Maintain weight', isCompleted: true),
  );
  final meals = InMemoryMealsRepository(
    store: store,
    seedDefaultIfEmpty: false,
  );
  final now = DateTime.now();
  await meals.saveMeal(_mealAt(now, id: 'd0', cal: 1900, p: 95, c: 210, f: 58));
  await meals.saveMeal(
    _mealAt(
      now.subtract(const Duration(days: 1)),
      id: 'd1',
      cal: 1800,
      p: 100,
      c: 200,
      f: 55,
    ),
  );
  await meals.saveMeal(
    _mealAt(
      now.subtract(const Duration(days: 2)),
      id: 'd2',
      cal: 2000,
      p: 105,
      c: 220,
      f: 60,
    ),
  );
  return InMemoryProgressRepository(
    mealsRepository: meals,
    onboardingRepository: onboarding,
  );
}

void main() {
  group('InMemoryProgressRepository', () {
    test('returns 0 intake when no meals are logged yet', () async {
      final meals = InMemoryMealsRepository(seedDefaultIfEmpty: false);
      final onboarding = InMemoryOnboardingRepository();
      final repository = InMemoryProgressRepository(
        mealsRepository: meals,
        onboardingRepository: onboarding,
      );
      addTearDown(repository.dispose);

      final snapshot = await repository.getProgress(ProgressRange.today);

      expect(snapshot.range, ProgressRange.today);
      expect(snapshot.dailyTitle, 'Daily intake');
      expect(snapshot.statusChipLabel, 'Start logging');
      expect(snapshot.comparisons.first.consumed, 0);
      expect(
        snapshot.comparisons.first.target,
        onboarding.effectiveTargets.calories,
      );
      expect(snapshot.weeklyDays.length, 7);
      expect(snapshot.weeklyDays.last.isToday, isTrue);
      expect(snapshot.pattern.hasEnoughData, isFalse);
    });

    test(
      'computes real today totals and logged-only 7/30-day averages',
      () async {
        final repository = await _seededProgressRepo();
        addTearDown(repository.dispose);

        final today = await repository.getProgress(ProgressRange.today);
        final week = await repository.getProgress(ProgressRange.last7Days);
        final month = await repository.getProgress(ProgressRange.last30Days);

        expect(today.comparisons.first.consumed, 1900);
        expect(today.comparisons[1].consumed, 95);
        expect(today.statusChipLabel, 'On track');

        // 3 logged days: (1900 + 1800 + 2000) / 3 = 1900 kcal avg.
        expect(week.dailyTitle, 'Daily average');
        expect(week.comparisons.first.consumed, 1900);
        expect(week.weeklyDays.where((d) => d.hasData).length, 3);
        expect(week.pattern.hasEnoughData, isTrue);
        expect(week.pattern.coverageLabel, contains('3 of 7 days'));
        expect(week.pattern.coverageLabel, contains('3-day streak'));

        expect(month.dailyTitle, '30-day average');
        expect(month.pattern.coverageLabel, contains('3 of 30 days'));
      },
    );
  });

  group('ProgressBloc', () {
    late InMemoryProgressRepository repository;
    late ProgressBloc bloc;

    setUp(() async {
      repository = await _seededProgressRepo();
      bloc = ProgressBloc(
        getProgressSnapshot: GetProgressSnapshot(repository),
        repository: repository,
      );
    });

    tearDown(() {
      bloc.close();
      repository.dispose();
    });

    test('initial state has expected defaults', () {
      expect(bloc.state.status, ProgressStatus.initial);
      expect(bloc.state.selectedRange, ProgressRange.today);
      expect(bloc.state.snapshot, isNull);
    });

    test('emits loading then success on ProgressStarted', () async {
      bloc.add(const ProgressStarted());

      await expectLater(
        bloc.stream,
        emitsInOrder([
          predicate<ProgressState>((s) => s.status == ProgressStatus.loading),
          predicate<ProgressState>(
            (s) =>
                s.status == ProgressStatus.success &&
                s.snapshot != null &&
                s.snapshot!.comparisons.length == 4,
          ),
        ]),
      );
    });

    test(
      'updates selectedRange and snapshot on ProgressRangeChanged',
      () async {
        bloc.add(const ProgressStarted());
        await bloc.stream.firstWhere((s) => s.status == ProgressStatus.success);

        bloc.add(const ProgressRangeChanged(ProgressRange.last7Days));

        await expectLater(
          bloc.stream,
          emitsInOrder([
            predicate<ProgressState>(
              (s) =>
                  s.status == ProgressStatus.loading &&
                  s.selectedRange == ProgressRange.last7Days,
            ),
            predicate<ProgressState>(
              (s) =>
                  s.status == ProgressStatus.success &&
                  s.snapshot?.range == ProgressRange.last7Days &&
                  s.snapshot?.dailyTitle == 'Daily average',
            ),
          ]),
        );
      },
    );

    test('emits failure when repository throws', () async {
      final failingBloc = ProgressBloc(
        getProgressSnapshot: GetProgressSnapshot(_FailingProgressRepository()),
      );
      addTearDown(failingBloc.close);

      failingBloc.add(const ProgressStarted());

      await expectLater(
        failingBloc.stream,
        emitsInOrder([
          predicate<ProgressState>((s) => s.status == ProgressStatus.loading),
          predicate<ProgressState>(
            (s) => s.status == ProgressStatus.failure && s.errorMessage != null,
          ),
        ]),
      );
    });
  });

  group('Progress & Insights Widget Tests', () {
    Widget wrapScreen(Widget child, ProgressRepository repository) {
      return BlocProvider<ProgressBloc>(
        create: (_) => ProgressBloc(
          getProgressSnapshot: GetProgressSnapshot(repository),
          repository: repository,
        )..add(const ProgressStarted()),
        child: MaterialApp(theme: AppTheme.light, home: child),
      );
    }

    testWidgets('ProgressScreen renders floating daily card and weekly table', (
      tester,
    ) async {
      final repo = await tester.runAsync(_seededProgressRepo);
      addTearDown(repo!.dispose);
      await tester.pumpWidget(wrapScreen(const ProgressScreen(), repo));
      await tester.pumpAndSettle();

      expect(find.text('Progress'), findsWidgets);
      expect(find.text('Your progress.'), findsOneWidget);
      expect(find.text('Today’s nutrition'), findsOneWidget);
      expect(find.text('Daily'), findsOneWidget);
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('Explore nutrition insights'), findsOneWidget);
    });

    testWidgets('ProgressScreen adapts cleanly on narrow 360x640 viewport', (
      tester,
    ) async {
      final repo = await tester.runAsync(_seededProgressRepo);
      addTearDown(repo!.dispose);
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(wrapScreen(const ProgressScreen(), repo));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Today’s nutrition'), findsOneWidget);
    });

    testWidgets(
      'InsightsScreen renders selector, comparisons, suggestion, and updates range',
      (tester) async {
        final repo = await tester.runAsync(_seededProgressRepo);
        addTearDown(repo!.dispose);
        await tester.pumpWidget(wrapScreen(const InsightsScreen(), repo));
        await tester.pumpAndSettle();

        final now = DateTime.now();
        final todayLabel = InsightsScreen.periodLabel(ProgressRange.today, now);
        final weekLabel = InsightsScreen.periodLabel(
          ProgressRange.last7Days,
          now,
        );
        expect(find.text('Nutrition insights.'), findsOneWidget);
        expect(find.text(todayLabel), findsOneWidget);
        expect(find.text('Today vs. your targets'), findsOneWidget);
        expect(find.text('A next-meal idea · Today only'), findsOneWidget);
        expect(find.text('Active rhythm'), findsOneWidget);

        await tester.tap(find.text(todayLabel));
        await tester.pumpAndSettle();

        await tester.tap(find.text(weekLabel));
        await tester.pumpAndSettle();

        expect(find.text(weekLabel), findsOneWidget);
        expect(find.text('Daily average vs. your targets'), findsOneWidget);
        expect(find.text('Weekly consistency'), findsOneWidget);
      },
    );
  });

  group('Progress is truthful', () {
    Future<InMemoryProgressRepository> repoWith({
      OnboardingProfile profile = const OnboardingProfile(
        goal: 'Maintain weight',
        isCompleted: true,
      ),
      required List<(int daysAgo, int cal, int protein)> logs,
    }) async {
      final store = InMemoryKeyValueStore();
      final onboarding = InMemoryOnboardingRepository(store: store);
      await onboarding.complete(profile);
      final meals = InMemoryMealsRepository(
        store: store,
        seedDefaultIfEmpty: false,
      );
      final now = DateTime.now();
      for (final (daysAgo, cal, protein) in logs) {
        await meals.saveMeal(
          _mealAt(
            now.subtract(Duration(days: daysAgo)),
            id: 'log-$daysAgo',
            cal: cal,
            p: protein,
            c: 100,
            f: 30,
          ),
        );
      }
      final repository = InMemoryProgressRepository(
        mealsRepository: meals,
        onboardingRepository: onboarding,
      );
      addTearDown(repository.dispose);
      return repository;
    }

    test('an unfinished today does not pull the averages down', () async {
      final repository = await repoWith(logs: [(1, 2000, 110), (0, 300, 10)]);

      final week = await repository.getProgress(ProgressRange.last7Days);
      final month = await repository.getProgress(ProgressRange.last30Days);

      expect(week.comparisons.first.consumed, 2000);
      expect(month.comparisons.first.consumed, 2000);
      expect(week.statusChipLabel, 'On track');
      expect(week.estimateDisclosure, contains('Today is left out'));
      // Coverage still counts today as a logged day.
      expect(week.pattern.coverageLabel, contains('2 of 7 days'));
    });

    test('when only today is logged it is shown as so far', () async {
      final repository = await repoWith(logs: [(0, 600, 30)]);

      final week = await repository.getProgress(ProgressRange.last7Days);

      expect(week.statusChipLabel, 'Today so far');
      expect(week.estimateDisclosure, contains('Averages start tomorrow'));
      expect(week.comparisons.first.consumed, 600);
    });

    for (final label in ['Milk', 'Dairy']) {
      test('a "$label" allergy never gets a yogurt idea', () async {
        final repository = await repoWith(
          profile: OnboardingProfile(
            goal: 'Maintain weight',
            allergies: {label},
            dietaryPreferences: const {'Vegetarian'},
            isCompleted: true,
          ),
          logs: [(0, 500, 10)],
        );

        final today = await repository.getProgress(ProgressRange.today);

        expect(today.suggestion.description, isNot(contains('yogurt')));
        expect(today.suggestion.description, contains('lentils'));
      });
    }

    test(
      'without a diet, a milk allergy drops yogurt but keeps chicken',
      () async {
        final repository = await repoWith(
          profile: const OnboardingProfile(
            goal: 'Maintain weight',
            allergies: {'Milk'},
            isCompleted: true,
          ),
          logs: [(0, 500, 10)],
        );

        final today = await repository.getProgress(ProgressRange.today);

        expect(today.suggestion.description, isNot(contains('yogurt')));
        expect(today.suggestion.description, contains('grilled chicken'));
      },
    );

    test('on track makes no claim about dietary preferences', () async {
      final repository = await repoWith(logs: [(0, 2000, 125)]);
      final today = await repository.getProgress(ProgressRange.today);
      final targets = today.comparisons;
      expect(targets.first.target, greaterThan(0));

      final onTrack = await repoWith(
        logs: [(0, targets.first.target, targets[1].target)],
      );
      final snapshot = await onTrack.getProgress(ProgressRange.today);

      expect(snapshot.suggestion.categoryLabel, 'ON TRACK');
      expect(
        snapshot.suggestion.description,
        isNot(contains('dietary preferences')),
      );
    });
  });
}
