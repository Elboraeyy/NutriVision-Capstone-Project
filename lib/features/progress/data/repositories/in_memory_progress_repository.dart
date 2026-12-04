import 'dart:async';

import 'package:intl/intl.dart';

import '../../../../core/utils/allergens.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../meals/domain/entities/logged_meal.dart';
import '../../../meals/domain/repositories/meals_repository.dart';
import '../../../onboarding/domain/entities/nutrition_targets.dart';
import '../../../recommendations/domain/entities/recipe.dart';
import '../../../onboarding/domain/entities/onboarding_profile.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../../onboarding/domain/services/nutrition_target_calculator.dart';
import '../../../recommendations/domain/repositories/recommendations_repository.dart';
import '../../../water_tracker/domain/repositories/water_repository.dart';
import '../../domain/entities/insight_summary.dart';
import '../../domain/entities/nutrient_comparison.dart';
import '../../domain/entities/nutrition_tip.dart';
import '../../domain/entities/progress_snapshot.dart';
import '../../domain/entities/weekly_nutrient_day.dart';
import '../../domain/repositories/progress_repository.dart';
import '../services/nutrition_tip_engine.dart';
import '../../../../core/utils/calendar_days.dart';
import '../../../meals/domain/services/meal_slot_resolver.dart';

class _DailyTotals {
  const _DailyTotals({
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    this.mealsCount = 0,
  });

  final int calories;
  final int protein;
  final int carbs;
  final int fat;
  final int mealsCount;
}

/// Real-time implementation of [ProgressRepository] computed solely from
/// [MealsRepository] logs and [OnboardingRepository] personalized targets.
class InMemoryProgressRepository implements ProgressRepository {
  InMemoryProgressRepository({
    MealsRepository? mealsRepository,
    OnboardingRepository? onboardingRepository,
    AuthRepository? authRepository,
    WaterRepository? waterRepository,
    RecommendationsRepository? recommendationsRepository,
  }) : _mealsRepository = mealsRepository,
       _onboardingRepository = onboardingRepository,
       _authRepository = authRepository,
       _waterRepository = waterRepository,
       _recommendationsRepository = recommendationsRepository {
    _mealsSub = _mealsRepository?.changes.listen((_) => _notifyChanges());
    _profileSub = _onboardingRepository?.profileChanges.listen(
      (_) => _notifyChanges(),
    );
    _authSub = _authRepository?.userChanges.listen((_) => _notifyChanges());
  }

  final MealsRepository? _mealsRepository;
  final OnboardingRepository? _onboardingRepository;
  final AuthRepository? _authRepository;
  final WaterRepository? _waterRepository;
  final RecommendationsRepository? _recommendationsRepository;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  StreamSubscription<void>? _mealsSub;
  StreamSubscription<dynamic>? _profileSub;
  StreamSubscription<dynamic>? _authSub;

  @override
  Stream<void> get changes => _changesController.stream;

  void _notifyChanges() {
    if (!_changesController.isClosed) {
      _changesController.add(null);
    }
  }

  @override
  Future<ProgressSnapshot> getProgress(ProgressRange range) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final profile = _onboardingRepository?.draft ?? const OnboardingProfile();
    final targets =
        _onboardingRepository?.effectiveTargets ??
        NutritionTargetCalculator.calculate(profile);

    final allMeals =
        (await _mealsRepository?.getRecentMeals() ?? const <LoggedMeal>[])
            .where((m) => m.isEaten)
            .toList(growable: false);

    final dailyMap = _groupByDateKey(allMeals);
    final weeklyDays = _buildLast7Days(today, dailyMap);
    final weekStart = CalendarDays.add(today, -6);
    final weekRangeLabel = _formatDateSpan(weekStart, today);

    final tips = await _buildTips(
      now: now,
      today: today,
      targets: targets,
      profile: profile,
      meals: allMeals,
      dailyMap: dailyMap,
    );
    final snapshot = _snapshotFor(
      range,
      today: today,
      targets: targets,
      profile: profile,
      dailyMap: dailyMap,
      weeklyDays: weeklyDays,
      weekRangeLabel: weekRangeLabel,
    );
    return snapshot.withTips(tips);
  }

  ProgressSnapshot _snapshotFor(
    ProgressRange range, {
    required DateTime today,
    required NutritionTargets targets,
    required OnboardingProfile profile,
    required Map<String, _DailyTotals> dailyMap,
    required List<WeeklyNutrientDay> weeklyDays,
    required String weekRangeLabel,
  }) {
    switch (range) {
      case ProgressRange.today:
        return _buildTodaySnapshot(
          today: today,
          targets: targets,
          profile: profile,
          dailyMap: dailyMap,
          weeklyDays: weeklyDays,
          weekRangeLabel: weekRangeLabel,
        );
      case ProgressRange.last7Days:
        return _buildWindowSnapshot(
          range: ProgressRange.last7Days,
          daysInWindow: 7,
          today: today,
          targets: targets,
          profile: profile,
          dailyMap: dailyMap,
          weeklyDays: weeklyDays,
          weekRangeLabel: weekRangeLabel,
        );
      case ProgressRange.last30Days:
        return _buildWindowSnapshot(
          range: ProgressRange.last30Days,
          daysInWindow: 30,
          today: today,
          targets: targets,
          profile: profile,
          dailyMap: dailyMap,
          weeklyDays: weeklyDays,
          weekRangeLabel: weekRangeLabel,
        );
    }
  }

  /// Tips from the user's own logs, water, and the recipes of the catalog
  /// that are safe for their allergies and diet.
  Future<List<NutritionTip>> _buildTips({
    required DateTime now,
    required DateTime today,
    required NutritionTargets targets,
    required OnboardingProfile profile,
    required List<LoggedMeal> meals,
    required Map<String, _DailyTotals> dailyMap,
  }) async {
    TipDay? dayFor(DateTime d) {
      final key = _dateKey(d);
      final totals = dailyMap[key];
      if (totals == null || totals.mealsCount == 0) return null;
      return TipDay(
        calories: totals.calories,
        protein: totals.protein,
        carbs: totals.carbs,
        fat: totals.fat,
        hasBreakfast: meals.any(
          (m) => m.dateKey == key && m.category.toLowerCase() == 'breakfast',
        ),
      );
    }

    final completed = <TipDay>[];
    for (var i = 1; i <= 7; i++) {
      final day = dayFor(CalendarDays.add(today, -i));
      if (day != null) completed.add(day);
    }
    final todayDay = dayFor(today);

    var waterMl = 0;
    var waterGoalMl = 0;
    try {
      final water = await _waterRepository?.getTodayWater();
      waterMl = water?.consumedMl ?? 0;
      waterGoalMl = water?.goalMl ?? 0;
    } on Object {
      // No water data: no water tip.
    }

    var recipes = const <Recipe>[];
    try {
      final all =
          await _recommendationsRepository?.getRecommendedRecipes().timeout(
            const Duration(seconds: 3),
          ) ??
          const <Recipe>[];
      final safe = all.where((r) => r.isSafeFor(profile.activeAllergies));
      final matching = safe
          .where((r) => r.matchesDiet(profile.dietaryPreferences))
          .toList();
      recipes = matching.isNotEmpty ? matching : safe.toList();
    } on Object {
      // The catalog is unreachable: tips are shown without a recipe.
    }

    return NutritionTipEngine.build(
      TipContext(
        targets: targets,
        now: now,
        today: todayDay,
        completedDays: completed,
        loggedDaysLast7: _countLoggedDays(today, 7, dailyMap),
        streakDays: _computeStreak(today, dailyMap),
        waterMl: waterMl,
        waterGoalMl: waterGoalMl,
        recipes: recipes,
        nextMealSlot: MealSlotResolver.nextSlot(meals, now),
      ),
    );
  }

  ProgressSnapshot _buildTodaySnapshot({
    required DateTime today,
    required NutritionTargets targets,
    required OnboardingProfile profile,
    required Map<String, _DailyTotals> dailyMap,
    required List<WeeklyNutrientDay> weeklyDays,
    required String weekRangeLabel,
  }) {
    final todayTotals = dailyMap[_dateKey(today)] ?? const _DailyTotals();
    final logged7DaysCount = _countLoggedDays(today, 7, dailyMap);
    final streakDays = _computeStreak(today, dailyMap);

    final comparisons = _buildComparisons(
      calories: todayTotals.calories,
      protein: todayTotals.protein,
      carbs: todayTotals.carbs,
      fat: todayTotals.fat,
      targets: targets,
      originSuffix: '',
    );

    final dateFormatted = DateFormat('EEEE, MMM d').format(today);
    final sourceSummary = todayTotals.mealsCount == 0
        ? '$dateFormatted · No meals logged yet'
        : '$dateFormatted · ${todayTotals.mealsCount} ${todayTotals.mealsCount == 1 ? 'meal' : 'meals'} logged';

    return ProgressSnapshot(
      range: ProgressRange.today,
      dailyTitle: 'Daily intake',
      statusChipLabel: _statusLabel(
        consumedCalories: todayTotals.calories,
        targetCalories: targets.calories,
        hasData: todayTotals.mealsCount > 0,
      ),
      dateAndSourceLabel: sourceSummary,
      comparisons: comparisons,
      estimateDisclosure:
          'Totals reflect only the meals you logged today compared with your ${targets.calories} kcal goal.',
      weekRangeLabel: weekRangeLabel,
      weeklyDays: weeklyDays,
      missingDataLegend:
          'Dashes indicate days with no logged meals yet. Today updates live as you log food.',
      dataScopeLabel:
          'Comparing today’s logged meals against your personal daily targets.',
      chartExplanation: todayTotals.mealsCount == 0
          ? 'Bars fill automatically once you log breakfast, lunch, dinner, or snacks.'
          : 'Bars represent today’s intake percentage toward each nutrition target.',
      suggestion: _buildSuggestion(
        calories: todayTotals.calories,
        protein: todayTotals.protein,
        carbs: todayTotals.carbs,
        fat: todayTotals.fat,
        targets: targets,
        profile: profile,
        hasData: todayTotals.mealsCount > 0,
        rangeLabel: 'today',
      ),
      pattern: ProgressPattern(
        title: logged7DaysCount >= 3 ? 'Active rhythm' : 'Emerging patterns',
        coverageLabel:
            '$logged7DaysCount of 7 days logged${streakDays > 0 ? ' · $streakDays-day streak' : ''}',
        description: logged7DaysCount < 3
            ? 'Log meals across a few more days to unlock multi-day timing, macro balance, and consistency patterns.'
            : 'You have logged $logged7DaysCount days over the past week with consistent tracking.',
        hasEnoughData: logged7DaysCount >= 3,
      ),
      transparencyTitle: 'How insights are calculated',
      transparencyDescription:
          'NutriVision computes totals exclusively from your logged meals and compares them with your calculated targets.',
    );
  }

  ProgressSnapshot _buildWindowSnapshot({
    required ProgressRange range,
    required int daysInWindow,
    required DateTime today,
    required NutritionTargets targets,
    required OnboardingProfile profile,
    required Map<String, _DailyTotals> dailyMap,
    required List<WeeklyNutrientDay> weeklyDays,
    required String weekRangeLabel,
  }) {
    final start = CalendarDays.add(today, -(daysInWindow - 1));
    var sumCal = 0;
    var sumProtein = 0;
    var sumCarbs = 0;
    var sumFat = 0;
    // Days with at least one logged meal (today included): coverage and streak.
    var loggedDays = 0;
    // Completed logged days (before today): the days the averages use.
    var averagedDays = 0;

    for (var i = 0; i < daysInWindow; i++) {
      final d = CalendarDays.add(start, i);
      final entry = dailyMap[_dateKey(d)];
      if (entry != null && entry.mealsCount > 0) {
        loggedDays++;
        if (d.isBefore(today)) {
          averagedDays++;
          sumCal += entry.calories;
          sumProtein += entry.protein;
          sumCarbs += entry.carbs;
          sumFat += entry.fat;
        }
      }
    }

    // Today is still being logged, so it is left out of the averages. When it
    // is the only logged day, it is shown as "so far" instead of an average.
    final todayEntry = dailyMap[_dateKey(today)];
    final onlyTodaySoFar =
        averagedDays == 0 && todayEntry != null && todayEntry.mealsCount > 0;
    if (onlyTodaySoFar) {
      averagedDays = 1;
      sumCal = todayEntry.calories;
      sumProtein = todayEntry.protein;
      sumCarbs = todayEntry.carbs;
      sumFat = todayEntry.fat;
    }

    final avgCal = averagedDays > 0 ? (sumCal / averagedDays).round() : 0;
    final avgProtein = averagedDays > 0
        ? (sumProtein / averagedDays).round()
        : 0;
    final avgCarbs = averagedDays > 0 ? (sumCarbs / averagedDays).round() : 0;
    final avgFat = averagedDays > 0 ? (sumFat / averagedDays).round() : 0;
    final streakDays = _computeStreak(today, dailyMap);
    final spanLabel = _formatDateSpan(start, today);
    final coveragePct = ((loggedDays / daysInWindow) * 100).round();

    return ProgressSnapshot(
      range: range,
      dailyTitle: range == ProgressRange.last7Days
          ? 'Daily average'
          : '30-day average',
      statusChipLabel: onlyTodaySoFar
          ? 'Today so far'
          : _statusLabel(
              consumedCalories: avgCal,
              targetCalories: targets.calories,
              hasData: loggedDays > 0,
            ),
      dateAndSourceLabel:
          '$spanLabel · $loggedDays of $daysInWindow days logged',
      comparisons: _buildComparisons(
        calories: avgCal,
        protein: avgProtein,
        carbs: avgCarbs,
        fat: avgFat,
        targets: targets,
        originSuffix: ' avg',
      ),
      estimateDisclosure: loggedDays == 0
          ? 'No meals logged in this window yet.'
          : onlyTodaySoFar
          ? 'Only today is logged so far. Averages start tomorrow, from completed days.'
          : 'Averages use your $averagedDays completed logged ${averagedDays == 1 ? 'day' : 'days'}. Today is left out until it ends.',
      weekRangeLabel: weekRangeLabel,
      weeklyDays: weeklyDays,
      missingDataLegend:
          'Only days with logged entries contribute to your $daysInWindow-day average.',
      dataScopeLabel: loggedDays == 0
          ? 'Log meals to build your $daysInWindow-day nutrition trend.'
          : onlyTodaySoFar
          ? 'Today so far compared with your daily goals.'
          : 'Averaged across $averagedDays completed logged ${averagedDays == 1 ? 'day' : 'days'} compared with your daily goals.',
      chartExplanation: loggedDays == 0
          ? 'No data recorded in the past $daysInWindow days yet.'
          : onlyTodaySoFar
          ? 'You are at $avgCal kcal so far today vs your ${targets.calories} kcal goal.'
          : 'Your daily calorie average sits at $avgCal kcal vs your ${targets.calories} kcal goal.',
      suggestion: _buildSuggestion(
        calories: avgCal,
        protein: avgProtein,
        carbs: avgCarbs,
        fat: avgFat,
        targets: targets,
        profile: profile,
        hasData: loggedDays > 0,
        rangeLabel: onlyTodaySoFar ? 'so far today' : 'on average',
      ),
      pattern: ProgressPattern(
        title: range == ProgressRange.last7Days
            ? 'Weekly consistency'
            : 'Monthly rhythm',
        coverageLabel:
            '$loggedDays of $daysInWindow days logged · $coveragePct% coverage${streakDays > 0 ? ' · $streakDays-day streak' : ''}',
        description: loggedDays < 3
            ? 'Keep logging meals across more days so NutriVision can identify reliable macro and calorie trends.'
            : onlyTodaySoFar
            ? 'Keep logging: averages use completed days.'
            : 'Across your $averagedDays completed logged ${averagedDays == 1 ? 'day' : 'days'}, average protein reached $avgProtein g against your ${targets.proteinGrams} g target.',
        hasEnoughData: loggedDays >= 3,
      ),
      transparencyTitle: 'How insights are calculated',
      transparencyDescription:
          'Unlogged days and today (until it ends) are excluded from averages so skipped or unfinished days never pull your nutrition numbers down.',
    );
  }

  List<NutrientComparison> _buildComparisons({
    required int calories,
    required int protein,
    required int carbs,
    required int fat,
    required NutritionTargets targets,
    required String originSuffix,
  }) {
    return [
      NutrientComparison(
        id: 'calories',
        label: 'Calories',
        unit: 'kcal',
        consumed: calories,
        target: targets.calories,
        scaleOriginLabel: '0 kcal$originSuffix',
      ),
      NutrientComparison(
        id: 'protein',
        label: 'Protein',
        unit: 'g',
        consumed: protein,
        target: targets.proteinGrams,
        scaleOriginLabel: '0 g$originSuffix',
      ),
      NutrientComparison(
        id: 'carbs',
        label: 'Carbohydrates',
        unit: 'g',
        consumed: carbs,
        target: targets.carbsGrams,
        scaleOriginLabel: '0 g$originSuffix',
      ),
      NutrientComparison(
        id: 'fat',
        label: 'Fat',
        unit: 'g',
        consumed: fat,
        target: targets.fatGrams,
        scaleOriginLabel: '0 g$originSuffix',
      ),
    ];
  }

  InsightSuggestion _buildSuggestion({
    required int calories,
    required int protein,
    required int carbs,
    required int fat,
    required NutritionTargets targets,
    required OnboardingProfile profile,
    required bool hasData,
    required String rangeLabel,
  }) {
    if (!hasData) {
      return const InsightSuggestion(
        categoryLabel: 'GET STARTED',
        headline: 'Log your first meal to unlock insights',
        description:
            'Once you scan or add a meal, NutriVision calculates your macro gaps and tailors recommendations safely around your allergies.',
        actionLabel: 'Log a meal on Home',
        targetRouteName: 'home',
      );
    }

    final proteinDiff = targets.proteinGrams - protein;
    final calDiff = targets.calories - calories;
    final proteinIdeas = _safeProteinIdea(profile);

    if (proteinDiff > 10) {
      final remainingText = calDiff > 0
          ? 'with $calDiff kcal remaining'
          : 'within your calorie budget';
      return InsightSuggestion(
        categoryLabel: 'PROTEIN SUGGESTION',
        headline: 'Close your $proteinDiff g protein gap',
        description:
            'You are at $protein g of your ${targets.proteinGrams} g target $rangeLabel ($remainingText). Adding $proteinIdeas closes the gap cleanly.',
        actionLabel: 'Browse safe recipes',
        targetRouteName: 'discover',
      );
    }

    if (calDiff < -150) {
      return InsightSuggestion(
        categoryLabel: 'CALORIE BALANCE',
        headline: '${calDiff.abs()} kcal above your target',
        description:
            'Your logged total of $calories kcal exceeds your ${targets.calories} kcal goal $rangeLabel. Pre-planning lighter portions helps balance the week.',
        actionLabel: 'Adjust meal plan',
        targetRouteName: 'meal-plan',
      );
    }

    if (calDiff > 350) {
      return InsightSuggestion(
        categoryLabel: 'ENERGY TARGET',
        headline: '$calDiff kcal remaining $rangeLabel',
        description:
            'You have room for another balanced meal before reaching ${targets.calories} kcal. Check your planned meals or saved recipes.',
        actionLabel: 'Explore meal ideas',
        targetRouteName: 'discover',
      );
    }

    return InsightSuggestion(
      categoryLabel: 'ON TRACK',
      headline: 'Balanced macros $rangeLabel',
      description:
          'You reached $calories of ${targets.calories} kcal and $protein g of ${targets.proteinGrams} g protein.',
      actionLabel: 'View meal plan',
      targetRouteName: 'meal-plan',
    );
  }

  String _safeProteinIdea(OnboardingProfile profile) {
    // Compared through the shared allergen vocabulary, so "Milk" (onboarding)
    // and "Dairy" (Goals & Preferences) both count.
    bool avoids(String allergen) =>
        Allergens.conflicts([allergen], profile.activeAllergies);
    final diets = profile.dietaryPreferences;
    if (diets.contains('Vegan')) {
      return avoids(Allergens.soy)
          ? 'roasted chickpeas or lentil bowls'
          : 'herb tofu, lentils, or roasted chickpeas';
    }
    if (diets.contains('Vegetarian')) {
      return avoids(Allergens.milk)
          ? 'lentils or chickpea bowls'
          : 'Greek yogurt or chickpea bowls';
    }
    if (diets.contains('Pescatarian')) {
      return avoids(Allergens.fish)
          ? 'lentils or chickpeas'
          : 'baked salmon or chickpeas';
    }
    final ideas = <String>['grilled chicken'];
    if (!avoids(Allergens.fish)) ideas.add('salmon');
    if (!avoids(Allergens.milk)) ideas.add('Greek yogurt');
    if (ideas.length == 1) ideas.add('roasted chickpeas');
    return ideas.join(' or ');
  }

  String _statusLabel({
    required int consumedCalories,
    required int targetCalories,
    required bool hasData,
  }) {
    if (!hasData) return 'Start logging';
    if (targetCalories <= 0) return 'Active';
    final ratio = consumedCalories / targetCalories;
    if (ratio < 0.70) return 'Light intake';
    if (ratio <= 1.12) return 'On track';
    return 'Above target';
  }

  Map<String, _DailyTotals> _groupByDateKey(List<LoggedMeal> meals) {
    final map = <String, _DailyTotals>{};
    for (final meal in meals) {
      final key = meal.dateKey;
      final existing = map[key] ?? const _DailyTotals();
      map[key] = _DailyTotals(
        calories: existing.calories + meal.nutrition.calories,
        protein: existing.protein + meal.nutrition.proteinGrams,
        carbs: existing.carbs + meal.nutrition.carbsGrams,
        fat: existing.fat + meal.nutrition.fatGrams,
        mealsCount: existing.mealsCount + 1,
      );
    }
    return map;
  }

  List<WeeklyNutrientDay> _buildLast7Days(
    DateTime today,
    Map<String, _DailyTotals> dailyMap,
  ) {
    const weekdayShort = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final list = <WeeklyNutrientDay>[];
    for (var i = 6; i >= 0; i--) {
      final d = CalendarDays.add(today, -i);
      final totals = dailyMap[_dateKey(d)];
      final isToday = i == 0;
      list.add(
        WeeklyNutrientDay(
          shortDay: isToday ? 'Today' : weekdayShort[d.weekday - 1],
          isToday: isToday,
          hasData: totals != null && totals.mealsCount > 0,
          calories: totals?.calories ?? 0,
          protein: totals?.protein ?? 0,
          carbs: totals?.carbs ?? 0,
          fat: totals?.fat ?? 0,
        ),
      );
    }
    return list;
  }

  int _countLoggedDays(
    DateTime today,
    int days,
    Map<String, _DailyTotals> dailyMap,
  ) {
    var count = 0;
    for (var i = 0; i < days; i++) {
      final d = CalendarDays.add(today, -i);
      final entry = dailyMap[_dateKey(d)];
      if (entry != null && entry.mealsCount > 0) count++;
    }
    return count;
  }

  int _computeStreak(DateTime today, Map<String, _DailyTotals> dailyMap) {
    var streak = 0;
    final todayEntry = dailyMap[_dateKey(today)];
    var cursor = (todayEntry != null && todayEntry.mealsCount > 0)
        ? today
        : CalendarDays.add(today, -1);
    while (true) {
      final entry = dailyMap[_dateKey(cursor)];
      if (entry == null || entry.mealsCount == 0) break;
      streak++;
      cursor = CalendarDays.add(cursor, -1);
    }
    return streak;
  }

  static String _dateKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  static String _formatDateSpan(DateTime start, DateTime end) {
    final f = DateFormat('MMM d');
    return '${f.format(start)} – ${f.format(end)}';
  }

  void dispose() {
    _mealsSub?.cancel();
    _profileSub?.cancel();
    _authSub?.cancel();
    _changesController.close();
  }
}
