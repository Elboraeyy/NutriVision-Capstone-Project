import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/features/home/domain/entities/home_dashboard.dart';
import 'package:nutrivision_capstone_project/features/home/domain/repositories/home_repository.dart';
import 'package:nutrivision_capstone_project/features/home/domain/usecases/get_home_dashboard.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/bloc/home_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/services/meal_slot_resolver.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/delete_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/get_recent_meals.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/usecases/save_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/bloc/meals_bloc.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/add_food_entry_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/food_diary_screen.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/widgets/food_diary_widgets.dart';
import 'package:nutrivision_capstone_project/features/meals/presentation/screens/meal_details_screen.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_meal_suggestion_card.dart';
import 'package:nutrivision_capstone_project/main.dart';

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _flushUi(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Slot Home's AI suggestion targets right now: the next meal by the order
/// of what was eaten (same rule as Home, owner decision 2026-12-04).
String get _suggestionSlot =>
    MealSlotResolver.nextSlot([_seededMeal()], DateTime.now());

/// A slot that never collides with the suggestion slot.
String get _seededSlot =>
    MealSlotResolver.nextSlot([
          _seededMeal(category: 'Lunch'),
        ], DateTime.now()) ==
        'Lunch'
    ? 'Breakfast'
    : 'Lunch';

const _seededMealId = 'test-diary-meal';

/// Not a recipe title, so it never matches the time-of-day AI suggestion
/// (at lunch the suggestion is "Chicken & quinoa bowl").
const _seededMealName = 'Herbed lentil test bowl';

LoggedMeal _seededMeal({String? category}) {
  final now = DateTime.now();
  return LoggedMeal(
    id: _seededMealId,
    name: _seededMealName,
    category: category ?? _seededSlot,
    timeLabel: '12:30 PM',
    servingLabel: '1 bowl',
    imageUrl: '',
    nutrition: MealNutrition.fromTotals(
      calories: 520,
      proteinGrams: 40,
      carbsGrams: 54,
      fatGrams: 16,
    ),
    foods: const [],
    loggedAt: DateTime(now.year, now.month, now.day, 12, 30),
  );
}

Future<void> _openDiary(WidgetTester tester, {bool seed = true}) async {
  SharedPreferences.setMockInitialValues({});
  _setPhoneViewport(tester);
  AppRouter.router.go('/meals/diary');
  await tester.pumpWidget(const NutriVisionApp());
  await _flushUi(tester);
  if (seed) {
    tester
        .element(find.byType(FoodDiaryScreen))
        .read<MealsBloc>()
        .add(MealSaveRequested(_seededMeal()));
  }
  // Let Home rebuild its dashboard (and suggestion) after meal changes.
  tester
      .element(find.byType(FoodDiaryScreen))
      .read<HomeBloc>()
      .add(const HomeDashboardRequested());
  await _flushUi(tester);
  await _flushUi(tester);
}

String _sectionTitle(String category) =>
    category == 'Snack' ? 'Snacks' : category;

String _isoDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

MealsState _mealsState(WidgetTester tester) =>
    tester.element(find.byType(FoodDiaryScreen)).read<MealsBloc>().state;

/// Finds the widget that declares [label] (exact text or pattern).
Finder _labelled(Pattern label) => find.byWidgetPredicate((widget) {
  if (widget is! Semantics) return false;
  final value = widget.properties.label;
  if (value == null) return false;
  return label is RegExp ? label.hasMatch(value) : value == label;
});

/// Scrolls [finder] to the middle of the viewport, clear of the overlaid
/// header, then taps it.
Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(finder), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(finder);
  await _flushUi(tester);
}

Future<void> _tapLabel(WidgetTester tester, String label) =>
    _tapVisible(tester, _labelled(label));

/// Meals repository whose next [failuresLeft] saves throw.
class _FlakyMealsRepository extends InMemoryMealsRepository {
  _FlakyMealsRepository({required this.failuresLeft})
    : super(seedDefaultIfEmpty: false);

  int failuresLeft;
  int saveAttempts = 0;

  @override
  Future<void> saveMeal(LoggedMeal meal) async {
    saveAttempts++;
    if (failuresLeft > 0) {
      failuresLeft--;
      throw Exception('storage unavailable');
    }
    return super.saveMeal(meal);
  }
}

/// Home repository with a fixed dinner suggestion.
class _DinnerSuggestionHomeRepository implements HomeRepository {
  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<HomeDashboard> getDashboard() async => const HomeDashboard(
    dayLabel: 'Today',
    nutrition: NutritionSummary(
      consumedCalories: 0,
      remainingCalories: 2000,
      goalCalories: 2000,
      protein: MacroSummary(label: 'Protein', consumed: 0, goal: 120),
      carbs: MacroSummary(label: 'Carbs', consumed: 0, goal: 245),
      fat: MacroSummary(label: 'Fat', consumed: 0, goal: 60),
    ),
    water: WaterSummary(consumedMl: 0, goalMl: 2000),
    suggestion: MealSuggestion(
      recipeId: 'lemon-salmon',
      title: 'Lemon salmon & couscous',
      description: 'Helps close your protein gap.',
      calories: 420,
      proteinGrams: 30,
      carbsGrams: 48,
      fatGrams: 12,
      tag: 'For dinner',
    ),
  );

  @override
  Future<HomeDashboard> swapSuggestion() => getDashboard();
}

/// Pumps only the diary with the given meals repository and a dinner
/// suggestion, outside the full app.
Future<MealsBloc> _pumpIsolatedDiary(
  WidgetTester tester,
  _FlakyMealsRepository repository,
) async {
  _setPhoneViewport(tester);
  final mealsBloc = MealsBloc(
    getRecentMeals: GetRecentMeals(repository),
    saveMeal: SaveMeal(repository),
    deleteMeal: DeleteMeal(repository),
    mealsRepository: repository,
  )..add(const MealsStarted());
  final homeBloc = HomeBloc(GetHomeDashboard(_DinnerSuggestionHomeRepository()))
    ..add(const HomeDashboardRequested());
  addTearDown(mealsBloc.close);
  addTearDown(homeBloc.close);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const FoodDiaryScreen()),
      GoRoute(
        path: '/home',
        name: 'home',
        builder: (_, _) => const SizedBox.shrink(),
      ),
      GoRoute(
        path: '/meals/diary',
        name: 'food-diary',
        builder: (_, _) => const FoodDiaryScreen(),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: mealsBloc),
        BlocProvider.value(value: homeBloc),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await _flushUi(tester);
  await _flushUi(tester);
  return mealsBloc;
}

AppMealSuggestionCard _suggestionCard(WidgetTester tester) =>
    tester.widget<AppMealSuggestionCard>(find.byType(AppMealSuggestionCard));

/// Taps "Add to diary" and waits for the save result.
Future<void> _tapAddToDiary(WidgetTester tester) async {
  final add = _labelled('Add to diary');
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(add), alignment: 0.5),
  );
  await tester.pump();
  await tester.tap(add);
  await tester.pump();
  await _flushUi(tester);
}

/// Lets the error toast time out so no timer is left pending.
Future<void> _dismissToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('renders the Figma diary layout for today', (tester) async {
    await _openDiary(tester);

    expect(find.text('Your food diary'), findsOneWidget);
    expect(find.text('A little more clarity, meal by meal.'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Daily intake'), findsOneWidget);
    expect(find.text('Logged food only'), findsOneWidget);
    for (final title in ['Breakfast', 'Lunch', 'Dinner', 'Snacks']) {
      expect(find.text(title), findsOneWidget);
      expect(_labelled('Add food to $title'), findsOneWidget);
    }
    expect(find.text(_seededMealName), findsOneWidget);
    expect(find.text('Est. 520 kcal'), findsOneWidget);
    expect(find.text('Scan meal'), findsNothing);
    expect(find.textContaining('your 1 eaten entry'), findsOneWidget);
  });

  testWidgets(
    'date switching shows the selected day and hides the suggestion',
    (tester) async {
      await _openDiary(tester);
      expect(find.text('Suggested for you'), findsOneWidget);

      await _tapLabel(tester, 'Previous day');
      final yesterday = DateUtils.addDaysToDate(
        DateUtils.dateOnly(DateTime.now()),
        -1,
      );
      expect(
        find.text(DateFormat('EEEE, MMM d').format(yesterday)),
        findsOneWidget,
      );
      expect(find.text('Today'), findsNothing);
      expect(find.text(_seededMealName), findsNothing);
      expect(
        find.text('No ${_sectionTitle(_seededSlot).toLowerCase()} logged yet'),
        findsOneWidget,
      );
      expect(find.text('Suggested for you'), findsNothing);

      await _tapLabel(tester, 'Next day');
      expect(find.text('Today'), findsOneWidget);
      expect(find.text(_seededMealName), findsOneWidget);
    },
  );

  // Owner request, 2026-12-03: swipe a meal card to delete it, with Undo.
  group('swipe to delete', () {
    Future<void> swipeAway(WidgetTester tester) async {
      final card = find.text(_seededMealName);
      await tester.runAsync(
        () => Scrollable.ensureVisible(tester.element(card), alignment: .5),
      );
      await tester.pump();
      await tester.drag(card, const Offset(-500, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await _flushUi(tester);
    }

    testWidgets('swiping a meal left deletes it and offers Undo', (
      tester,
    ) async {
      await _openDiary(tester);

      await swipeAway(tester);

      expect(find.text(_seededMealName), findsNothing);
      expect(
        _mealsState(tester).meals.any((m) => m.id == _seededMealId),
        isFalse,
      );
      expect(
        find.text('Removed "$_seededMealName" from your diary.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Undo'));
      await _flushUi(tester);
      await _flushUi(tester);

      expect(
        _mealsState(tester).meals.any((m) => m.id == _seededMealId),
        isTrue,
      );
      expect(find.text(_seededMealName), findsOneWidget);
    });

    // Owner reports, 2026-12-03 and 2026-12-04: the red showed in the card's
    // rounded corners. The red is now its own rounded pill on the right that
    // grows with the swipe, with a gap to the card.
    testWidgets('the red delete pill is separate from the swiping card', (
      tester,
    ) async {
      await _openDiary(tester);
      final card = find.text(_seededMealName);
      await tester.runAsync(
        () => Scrollable.ensureVisible(tester.element(card), alignment: .5),
      );
      await tester.pump();

      final gesture = await tester.startGesture(tester.getCenter(card));
      await gesture.moveBy(const Offset(-40, 0));
      await gesture.moveBy(const Offset(-110, 0));
      await tester.pump();

      final cardRect = tester.getRect(find.byType(DiaryMealCard));
      final pill = find.byType(DiaryDeleteBackground);
      expect(pill, findsOneWidget);
      final pillRect = tester.getRect(pill);
      expect(pillRect.left, greaterThan(cardRect.right));
      final decoration =
          tester
                  .widget<Container>(
                    find
                        .descendant(of: pill, matching: find.byType(Container))
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      expect(decoration.borderRadius, isNot(BorderRadius.zero));
      expect(decoration.borderRadius, isNotNull);

      await gesture.moveBy(const Offset(110, 0));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text(_seededMealName), findsOneWidget);
    });

    testWidgets('screen readers can delete without swiping', (tester) async {
      final semantics = tester.ensureSemantics();
      await _openDiary(tester);

      final node = tester.getSemantics(
        _labelled(RegExp('^$_seededMealName, ')),
      );
      expect(node.getSemanticsData().customSemanticsActionIds, isNotEmpty);
      semantics.dispose();
    });
  });

  testWidgets('tapping a logged meal opens its details', (tester) async {
    await _openDiary(tester);

    final card = _labelled(RegExp('^$_seededMealName, '));
    await _tapVisible(tester, card);

    expect(find.byType(MealDetailsScreen), findsOneWidget);
    expect(
      tester.widget<MealDetailsScreen>(find.byType(MealDetailsScreen)).mealId,
      _seededMealId,
    );
  });

  testWidgets('every meal slot adds food for the selected day and slot', (
    tester,
  ) async {
    await _openDiary(tester);
    await _tapLabel(tester, 'Previous day');
    final yesterdayIso = _isoDate(
      DateUtils.addDaysToDate(DateUtils.dateOnly(DateTime.now()), -1),
    );

    const slots = {
      'Breakfast': 'Breakfast',
      'Lunch': 'Lunch',
      'Dinner': 'Dinner',
      'Snacks': 'Snack',
    };
    for (final entry in slots.entries) {
      await _tapLabel(tester, 'Add food to ${entry.key}');
      expect(find.byType(AddFoodEntryScreen), findsOneWidget);
      final screen = tester.widget<AddFoodEntryScreen>(
        find.byType(AddFoodEntryScreen),
      );
      expect(screen.initialCategory, entry.value);
      expect(screen.dateIso, yesterdayIso);

      AppRouter.router.pop();
      await _flushUi(tester);
      expect(find.byType(FoodDiaryScreen), findsOneWidget);
    }
  });

  testWidgets('an empty slot message also opens add food for that slot', (
    tester,
  ) async {
    await _openDiary(tester);

    // Any slot that is empty and has no suggestion.
    final category = [
      'Breakfast',
      'Lunch',
      'Dinner',
      'Snack',
    ].firstWhere((c) => c != _seededSlot && c != _suggestionSlot);
    final title = _sectionTitle(category).toLowerCase();
    final empty = _labelled(RegExp('^No $title logged yet'));
    await _tapVisible(tester, empty);

    expect(find.byType(AddFoodEntryScreen), findsOneWidget);
    final screen = tester.widget<AddFoodEntryScreen>(
      find.byType(AddFoodEntryScreen),
    );
    expect(screen.initialCategory, category);
    expect(screen.dateIso, _isoDate(DateTime.now()));
  });

  testWidgets('the AI suggestion shows only under its own empty slot today', (
    tester,
  ) async {
    await _openDiary(tester);
    expect(find.text('Suggested for you'), findsOneWidget);

    // It sits in the suggestion slot: after that header, before the next one.
    final slots = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];
    final index = slots.indexOf(_suggestionSlot);
    final cardTop = tester.getTopLeft(find.text('Suggested for you')).dy;
    expect(
      cardTop,
      greaterThan(
        tester.getTopLeft(find.text(_sectionTitle(_suggestionSlot))).dy,
      ),
    );
    if (index < slots.length - 1) {
      expect(
        cardTop,
        lessThan(
          tester.getTopLeft(find.text(_sectionTitle(slots[index + 1]))).dy,
        ),
      );
    }
  });

  testWidgets(
    'adding the AI suggestion logs one entry to today and its slot, even when tapped twice',
    (tester) async {
      await _openDiary(tester, seed: false);
      expect(find.text('Suggested for you'), findsOneWidget);
      final before = _mealsState(tester).meals.length;
      // Nothing eaten yet: the slot comes from the clock.
      final slot = MealSlotResolver.nextSlot(
        _mealsState(tester).meals,
        DateTime.now(),
      );
      final title = tester
          .widget<AppMealSuggestionCard>(find.byType(AppMealSuggestionCard))
          .title;

      final add = _labelled('Add to diary');
      await tester.runAsync(
        () => Scrollable.ensureVisible(tester.element(add), alignment: 0.5),
      );
      await tester.pump();
      await tester.tap(add);
      await tester.pump();
      // A second tap on the same card is impossible: the action is disabled
      // while saving, and the card disappears once its slot has an entry.
      // (Another slot may then get its own suggestion.)
      final sameCard = find.byWidgetPredicate(
        (w) => w is AppMealSuggestionCard && w.title == title,
      );
      if (sameCard.evaluate().isNotEmpty) {
        expect(
          tester.widget<AppMealSuggestionCard>(sameCard).onAddToDiary,
          isNull,
        );
      }
      await _flushUi(tester);
      await _flushUi(tester);

      final meals = _mealsState(tester).meals;
      final todayIso = _isoDate(DateTime.now());
      final added = meals
          .where((m) => m.category == slot && m.dateKey == todayIso)
          .toList();
      expect(meals.length, before + 1);
      expect(added, hasLength(1));
      expect(
        added.single.id,
        'diary-suggestion-$todayIso-${slot.toLowerCase()}',
      );
      expect(find.text('Meal saved to diary'), findsOneWidget);

      // The slot is no longer empty, so its suggestion is gone.
      Navigator.of(tester.element(find.text('Meal saved to diary'))).pop();
      await _flushUi(tester);
      expect(sameCard, findsNothing);
    },
  );

  testWidgets(
    'two failed suggestion saves re-enable the action each time, then a retry succeeds',
    (tester) async {
      final repository = _FlakyMealsRepository(failuresLeft: 2);
      final mealsBloc = await _pumpIsolatedDiary(tester, repository);
      const error = 'Couldn’t add the suggestion to your diary. Try again.';
      final todayIso = _isoDate(DateTime.now());

      expect(find.text('Suggested for you'), findsOneWidget);
      expect(_suggestionCard(tester).onAddToDiary, isNotNull);

      for (var attempt = 1; attempt <= 2; attempt++) {
        await _tapAddToDiary(tester);

        expect(repository.saveAttempts, attempt);
        expect(mealsBloc.state.status, MealsStatus.failure);
        expect(find.text(error), findsOneWidget);
        // Still on today's diary, with the action enabled for a retry.
        expect(find.byType(FoodDiaryScreen), findsOneWidget);
        expect(find.text('Today'), findsOneWidget);
        expect(find.text('Suggested for you'), findsOneWidget);
        expect(_suggestionCard(tester).onAddToDiary, isNotNull);
        expect(mealsBloc.state.meals, isEmpty);

        await _dismissToast(tester);
      }

      await _tapAddToDiary(tester);

      expect(repository.saveAttempts, 3);
      final saved = mealsBloc.state.meals;
      expect(saved, hasLength(1));
      expect(saved.single.id, 'diary-suggestion-$todayIso-dinner');
      expect(saved.single.category, 'Dinner');
      expect(saved.single.dateKey, todayIso);
      expect(find.text('Meal saved to diary'), findsOneWidget);
      expect(find.text(error), findsNothing);

      Navigator.of(tester.element(find.text('Meal saved to diary'))).pop();
      await _flushUi(tester);
      expect(find.text('Suggested for you'), findsNothing);
      expect(find.text('Lemon salmon & couscous'), findsOneWidget);
    },
  );
}
