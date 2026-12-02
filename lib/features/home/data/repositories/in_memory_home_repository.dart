import 'dart:async';

import 'package:intl/intl.dart';

import '../../../meals/domain/entities/logged_meal.dart';
import '../../../meals/domain/repositories/meals_repository.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../../recommendations/domain/entities/recipe.dart';
import '../../../recommendations/domain/repositories/recommendations_repository.dart';
import '../../../water_tracker/domain/repositories/water_repository.dart';
import '../../domain/entities/home_dashboard.dart';
import '../services/home_suggestion_ranker.dart';
import '../../domain/repositories/home_repository.dart';

/// Aggregates real user nutrition targets, logged meals, hydration, and
/// personalized safe meal suggestions for the Home dashboard.
class InMemoryHomeRepository implements HomeRepository {
  InMemoryHomeRepository({
    OnboardingRepository? onboardingRepository,
    MealsRepository? mealsRepository,
    WaterRepository? waterRepository,
    RecommendationsRepository? recommendationsRepository,
  }) : _onboardingRepository = onboardingRepository,
       _mealsRepository = mealsRepository,
       _waterRepository = waterRepository,
       _recommendationsRepository = recommendationsRepository {
    void forwardChange(void _) {
      if (!_changesController.isClosed) {
        _changesController.add(null);
      }
    }

    if (mealsRepository != null) {
      _subscriptions.add(mealsRepository.changes.listen(forwardChange));
    }
    if (waterRepository != null) {
      _subscriptions.add(waterRepository.changes.listen(forwardChange));
    }
    if (onboardingRepository != null) {
      _subscriptions.add(
        onboardingRepository.profileChanges.listen((_) => forwardChange(null)),
      );
    }
    if (recommendationsRepository != null) {
      _subscriptions.add(
        recommendationsRepository.changes.listen(forwardChange),
      );
    }
  }

  final OnboardingRepository? _onboardingRepository;
  final MealsRepository? _mealsRepository;
  final WaterRepository? _waterRepository;
  final RecommendationsRepository? _recommendationsRepository;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  /// How many times the user swapped the suggestion; rotates through the
  /// ranked suitable recipes.
  int _suggestionSwaps = 0;

  @override
  Stream<void> get changes => _changesController.stream;

  @override
  Future<HomeDashboard> swapSuggestion() async {
    _suggestionSwaps++;
    return getDashboard();
  }

  @override
  Future<HomeDashboard> getDashboard() async {
    final now = DateTime.now();
    final dayLabel = DateFormat('EEEE, MMM d').format(now);
    final greetingLabel = _greetingForHour(now.hour);

    await _onboardingRepository?.initialize();
    final profile = _onboardingRepository?.draft;
    final targets = profile?.effectiveTargets;
    final goalCalories = targets?.calories ?? 2000;
    final goalProtein = targets?.proteinGrams ?? 125;
    final goalCarbs = targets?.carbsGrams ?? 225;
    final goalFat = targets?.fatGrams ?? 67;

    final allMeals =
        await _mealsRepository?.getRecentMeals() ?? const <LoggedMeal>[];
    final todayMeals = allMeals
        .where((meal) {
          if (!meal.isEaten) return false;
          final dt = meal.effectiveLoggedAt;
          return dt.year == now.year &&
              dt.month == now.month &&
              dt.day == now.day;
        })
        .toList(growable: false);

    var consumedCal = 0;
    var consumedProtein = 0;
    var consumedCarbs = 0;
    var consumedFat = 0;

    for (final meal in todayMeals) {
      consumedCal += meal.nutrition.calories;
      consumedProtein += meal.nutrition.proteinGrams;
      consumedCarbs += meal.nutrition.carbsGrams;
      consumedFat += meal.nutrition.fatGrams;
    }

    final remainingCalories = goalCalories > consumedCal
        ? goalCalories - consumedCal
        : 0;

    final waterIntake = await _waterRepository?.getTodayWater();
    final waterSummary = WaterSummary(
      consumedMl: waterIntake?.consumedMl ?? 0,
      goalMl: waterIntake?.goalMl ?? (targets?.waterMl ?? 2000),
    );

    final latestMeal = todayMeals.isNotEmpty
        ? todayMeals.first
        : (allMeals.isNotEmpty ? allMeals.first : null);
    final recentMeal = latestMeal == null
        ? null
        : RecentMeal(
            id: latestMeal.id,
            title: latestMeal.name,
            time:
                '${latestMeal.category} · ${DateFormat('h:mm a').format(latestMeal.effectiveLoggedAt)}',
            calories: latestMeal.nutrition.calories,
            imageUrl: latestMeal.imageUrl,
          );

    // Recipes logged in the last three days are not suggested again.
    final recentRecipeIds = {
      for (final meal in allMeals)
        if (meal.recipeId != null &&
            now.difference(meal.effectiveLoggedAt).inDays < 3)
          meal.recipeId!,
    };
    final suggestion = await _buildSuggestion(
      hour: now.hour,
      recentRecipeIds: recentRecipeIds,
      remainingCalories: remainingCalories,
      remainingProtein: goalProtein > consumedProtein
          ? goalProtein - consumedProtein
          : 0,
    );

    return HomeDashboard(
      dayLabel: dayLabel,
      greetingLabel: greetingLabel,
      nutrition: NutritionSummary(
        consumedCalories: consumedCal,
        remainingCalories: remainingCalories,
        goalCalories: goalCalories,
        protein: MacroSummary(
          label: 'Protein',
          consumed: consumedProtein,
          goal: goalProtein,
        ),
        carbs: MacroSummary(
          label: 'Carbs',
          consumed: consumedCarbs,
          goal: goalCarbs,
        ),
        fat: MacroSummary(label: 'Fat', consumed: consumedFat, goal: goalFat),
      ),
      water: waterSummary,
      recentMeal: recentMeal,
      hasLoggedMeals: allMeals.any((meal) => meal.isEaten),
      suggestion: suggestion,
    );
  }

  Future<MealSuggestion?> _buildSuggestion({
    required int hour,
    Set<String> recentRecipeIds = const {},
    required int remainingCalories,
    required int remainingProtein,
  }) async {
    List<Recipe> recipes;
    try {
      recipes =
          await _recommendationsRepository?.getRecommendedRecipes() ??
          const <Recipe>[];
    } catch (_) {
      // The recipe catalog is remote; when it is unreachable the dashboard
      // still loads and simply omits the suggestion card.
      recipes = const <Recipe>[];
    }
    if (recipes.isEmpty) return null;

    final mealSlot = _slotForHour(hour);
    final tagLabel = switch (mealSlot) {
      'Breakfast' => 'For breakfast',
      'Lunch' => 'For lunch',
      'Dinner' => 'For dinner',
      _ => 'Smart snack',
    };

    // Right for the hour, within the calories left, useful for the missing
    // protein, and not recently eaten (see HomeSuggestionRanker).
    final ranked = HomeSuggestionRanker.rank(
      recipes,
      slot: mealSlot,
      remainingCalories: remainingCalories,
      remainingProtein: remainingProtein,
      recentRecipeIds: recentRecipeIds,
    );
    final pool = ranked.length < HomeSuggestionRanker.swapPool
        ? ranked.length
        : HomeSuggestionRanker.swapPool;
    final chosen = ranked[_suggestionSwaps % pool];
    final String description;
    if (remainingProtein > 0 && remainingCalories > 0) {
      final fits = chosen.calories <= remainingCalories;
      final covers = chosen.proteinGrams >= remainingProtein;
      if (fits && covers) {
        description =
            'Covers your remaining $remainingProtein g of protein within the '
            '$remainingCalories kcal you have left.';
      } else if (fits) {
        description =
            'Adds ${chosen.proteinGrams} g of your remaining $remainingProtein '
            'g of protein and fits within your $remainingCalories kcal left.';
      } else {
        description =
            'Adds ${chosen.proteinGrams} g of your remaining $remainingProtein '
            'g of protein, but its ${chosen.calories} kcal is more than the '
            '$remainingCalories kcal you have left.';
      }
    } else if (remainingCalories > 0) {
      description =
          '${chosen.calories} kcal · ${chosen.protein} protein, from recipes '
          'that match your saved preferences.';
    } else {
      description =
          'Saved idea for your next meal (${chosen.calories} kcal · '
          '${chosen.protein} protein).';
    }

    return MealSuggestion(
      recipeId: chosen.id,
      title: chosen.title,
      description: description,
      calories: chosen.calories,
      proteinGrams: chosen.proteinGrams,
      carbsGrams: chosen.carbsGrams,
      fatGrams: chosen.fatGrams,
      tag: tagLabel,
      imageUrl: chosen.imageUrl,
    );
  }

  String _greetingForHour(int hour) {
    if (hour < 12) return 'Good morning, ';
    if (hour < 17) return 'Good afternoon, ';
    return 'Good evening, ';
  }

  String _slotForHour(int hour) {
    if (hour >= 5 && hour < 11) return 'Breakfast';
    if (hour >= 11 && hour < 16) return 'Lunch';
    if (hour >= 16 && hour < 22) return 'Dinner';
    return 'Snack';
  }

  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _changesController.close();
  }
}
