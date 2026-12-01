import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../meals/domain/entities/logged_meal.dart';
import '../../../meals/domain/repositories/meals_repository.dart';
import '../../../onboarding/domain/entities/nutrition_targets.dart';
import '../../../onboarding/domain/entities/onboarding_profile.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../../onboarding/domain/services/nutrition_target_calculator.dart';
import '../../../recommendations/domain/entities/recipe.dart';
import '../../../recommendations/domain/repositories/recommendations_repository.dart';
import '../../domain/entities/daily_meal_plan.dart';
import '../../domain/entities/plan_nutrition.dart';
import '../../domain/entities/planned_meal.dart';
import '../../domain/repositories/meal_plan_repository.dart';

class _MealTemplate {
  const _MealTemplate({
    required this.meal,
    this.allergens = const {},
    this.dietaryTags = const {},
    this.keywords = const {},
  });

  final PlannedMeal meal;
  final Set<String> allergens;
  final Set<String> dietaryTags;
  final Set<String> keywords;

  bool isSafeFor(Set<String> userAllergies) {
    if (userAllergies.isEmpty || allergens.isEmpty) return true;
    final lower = userAllergies.map((e) => e.toLowerCase()).toSet();
    return !allergens.any((a) => lower.contains(a.toLowerCase()));
  }

  bool matchesDiet(Set<String> userDiets) {
    if (userDiets.isEmpty || userDiets.contains('No preference')) return true;
    if (userDiets.contains('Vegan')) return dietaryTags.contains('vegan');
    if (userDiets.contains('Vegetarian')) {
      return dietaryTags.contains('vegetarian') ||
          dietaryTags.contains('vegan');
    }
    if (userDiets.contains('Pescatarian')) {
      return dietaryTags.contains('pescatarian') ||
          dietaryTags.contains('vegetarian') ||
          dietaryTags.contains('vegan');
    }
    return true;
  }
}

/// Persistent, preference-aware implementation of [MealPlanRepository].
class InMemoryMealPlanRepository implements MealPlanRepository {
  InMemoryMealPlanRepository({
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
    OnboardingRepository? onboardingRepository,
    MealsRepository? mealsRepository,
    RecommendationsRepository? recommendationsRepository,
  }) : _store = store,
       _authRepository = authRepository,
       _onboardingRepository = onboardingRepository,
       _mealsRepository = mealsRepository,
       _recommendationsRepository = recommendationsRepository {
    _authSub = _authRepository?.userChanges.listen((_) {
      unawaited(_reloadFromStore());
    });
    _profileSub = _onboardingRepository?.profileChanges.listen((_) {
      _notifyChanges();
    });
    _mealsSub = _mealsRepository?.changes.listen((_) {
      _notifyChanges();
    });
  }

  static const _storagePrefix = 'meal_plans_v1';

  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  final OnboardingRepository? _onboardingRepository;
  final MealsRepository? _mealsRepository;
  final RecommendationsRepository? _recommendationsRepository;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  StreamSubscription<dynamic>? _authSub;
  StreamSubscription<dynamic>? _profileSub;
  StreamSubscription<void>? _mealsSub;

  final Map<String, DailyMealPlan> _plansByDate = {};
  int _draftSequence = 0;
  bool _initialized = false;
  String? _loadedScopeId;

  int _breakfastIdx = 0;
  int _lunchIdx = 0;
  int _dinnerIdx = 0;
  int _snackIdx = 0;

  static const List<_MealTemplate> _breakfastPool = [
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm1_alt1',
        type: 'Breakfast',
        time: '8:00 AM',
        title: 'Berry & yogurt oats',
        calories: 420,
        protein: '24g',
        carbs: '56g',
        fat: '11g',
        imageUrl:
            'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=400',
        allergens: 'Contains: Dairy',
        tileColorHex: 0xFFF1E6B9,
      ),
      allergens: {'Dairy'},
      dietaryTags: {'vegetarian', 'high-protein'},
      keywords: {'oats', 'rolled oats', 'berries', 'yogurt', 'greek yogurt'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm1_alt2',
        type: 'Breakfast',
        time: '8:00 AM',
        title: 'Avocado & poached egg toast',
        calories: 390,
        protein: '20g',
        carbs: '42g',
        fat: '16g',
        imageUrl:
            'https://images.unsplash.com/photo-1525351484163-7529414344d8?w=400',
        allergens: 'Contains: Eggs, Gluten',
        tileColorHex: 0xFFE1E8D6,
      ),
      allergens: {'Eggs', 'Gluten'},
      dietaryTags: {'vegetarian'},
      keywords: {'avocado', 'egg', 'toast'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm1_alt3',
        type: 'Breakfast',
        time: '8:30 AM',
        title: 'Spinach & feta protein omelet',
        calories: 410,
        protein: '28g',
        carbs: '12g',
        fat: '22g',
        imageUrl:
            'https://images.unsplash.com/photo-1510693206972-df098062cb71?w=400',
        allergens: 'Contains: Eggs, Dairy',
        tileColorHex: 0xFFF2D7C8,
      ),
      allergens: {'Eggs', 'Dairy'},
      dietaryTags: {'vegetarian', 'high-protein', 'keto', 'low-carb'},
      keywords: {'spinach', 'eggs', 'feta'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm1_alt4',
        type: 'Breakfast',
        time: '8:00 AM',
        title: 'Chia berry oat bowl',
        calories: 375,
        protein: '16g',
        carbs: '58g',
        fat: '9g',
        imageUrl:
            'https://images.unsplash.com/photo-1517673400267-0251440c45dc?w=400',
        allergens: 'No declared allergens · Plant-based',
        tileColorHex: 0xFFF1E6B9,
      ),
      allergens: {},
      dietaryTags: {'vegan', 'vegetarian'},
      keywords: {'oats', 'rolled oats', 'berries', 'chia'},
    ),
  ];

  static const List<_MealTemplate> _lunchPool = [
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm2_alt1',
        type: 'Lunch',
        time: '12:30 PM',
        title: 'Chicken & quinoa bowl',
        calories: 580,
        protein: '48g',
        carbs: '62g',
        fat: '16g',
        imageUrl:
            'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?w=400',
        allergens: 'No declared allergens',
        tileColorHex: 0xFFE1E8D6,
        recipeId: 'sample-chicken-quinoa-bowl',
      ),
      allergens: {},
      dietaryTags: {'high-protein'},
      keywords: {'chicken', 'chicken breast', 'quinoa', 'spinach'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm2_alt2',
        type: 'Lunch',
        time: '1:00 PM',
        title: 'Mediterranean tuna power bowl',
        calories: 540,
        protein: '44g',
        carbs: '55g',
        fat: '14g',
        imageUrl:
            'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=400',
        allergens: 'Contains: Fish',
        tileColorHex: 0xFFF1E6B9,
      ),
      allergens: {'Fish'},
      dietaryTags: {'pescatarian', 'high-protein'},
      keywords: {'tuna', 'fish', 'quinoa'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm2_alt3',
        type: 'Lunch',
        time: '12:45 PM',
        title: 'Green tahini chickpea bowl',
        calories: 495,
        protein: '24g',
        carbs: '60g',
        fat: '18g',
        imageUrl:
            'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=400',
        allergens: 'Contains: Sesame',
        tileColorHex: 0xFFE1E8D6,
      ),
      allergens: {'Sesame'},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian'},
      keywords: {'chickpeas', 'spinach', 'quinoa', 'avocado'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm2_alt4',
        type: 'Lunch',
        time: '1:00 PM',
        title: 'Roasted lentil & veggie harvest bowl',
        calories: 480,
        protein: '25g',
        carbs: '64g',
        fat: '12g',
        imageUrl:
            'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=400',
        allergens: 'No declared allergens',
        tileColorHex: 0xFFE1E8D6,
      ),
      allergens: {},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian'},
      keywords: {'lentils', 'chickpeas', 'spinach', 'broccoli'},
    ),
  ];

  static const List<_MealTemplate> _dinnerPool = [
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm3_alt1',
        type: 'Dinner',
        time: '7:00 PM',
        title: 'Lemon salmon & couscous',
        calories: 420,
        protein: '30g',
        carbs: '48g',
        fat: '12g',
        imageUrl:
            'https://images.unsplash.com/photo-1467003909585-2f8a72700288?w=400',
        allergens: 'Contains: Fish, Gluten',
        tileColorHex: 0xFFF2D7C8,
        recipeId: 'sample-lemon-salmon-couscous',
      ),
      allergens: {'Fish', 'Gluten'},
      dietaryTags: {'pescatarian', 'high-protein'},
      keywords: {'salmon', 'couscous', 'broccoli'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm3_alt2',
        type: 'Dinner',
        time: '7:30 PM',
        title: 'Grilled turkey breast with sweet potato',
        calories: 520,
        protein: '45g',
        carbs: '58g',
        fat: '11g',
        imageUrl:
            'https://images.unsplash.com/photo-1532550907401-a500c9a57435?w=400',
        allergens: 'No declared allergens',
        tileColorHex: 0xFFE1E8D6,
      ),
      allergens: {},
      dietaryTags: {'high-protein'},
      keywords: {'turkey', 'chicken', 'sweet potato'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm3_alt3',
        type: 'Dinner',
        time: '7:15 PM',
        title: 'Baked herb salmon & brown rice',
        calories: 540,
        protein: '36g',
        carbs: '52g',
        fat: '18g',
        imageUrl:
            'https://images.unsplash.com/photo-1467003909585-2f8a72700288?w=400',
        allergens: 'Contains: Fish',
        tileColorHex: 0xFFF2D7C8,
      ),
      allergens: {'Fish'},
      dietaryTags: {'pescatarian', 'high-protein'},
      keywords: {'salmon', 'rice', 'broccoli'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm3_alt4',
        type: 'Dinner',
        time: '7:00 PM',
        title: 'Herb tofu & roasted veggie skillet',
        calories: 460,
        protein: '28g',
        carbs: '44g',
        fat: '17g',
        imageUrl:
            'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=400',
        allergens: 'Contains: Soy',
        tileColorHex: 0xFFE1E8D6,
      ),
      allergens: {'Soy'},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'high-protein'},
      keywords: {'tofu', 'broccoli', 'spinach'},
    ),
  ];

  static const List<_MealTemplate> _snackPool = [
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm4_alt1',
        type: 'Snack',
        time: '4:00 PM',
        title: 'Roasted chickpea crunch',
        calories: 230,
        protein: '8g',
        carbs: '27g',
        fat: '11g',
        imageUrl:
            'https://images.unsplash.com/photo-1541592106381-b31e9677c0e5?w=400',
        allergens: 'No declared allergens',
        tileColorHex: 0xFFF1E6B9,
        recipeId: 'sample-roasted-chickpea-crunch',
      ),
      allergens: {},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian'},
      keywords: {'chickpeas'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm4_alt2',
        type: 'Snack',
        time: '4:30 PM',
        title: 'Greek yogurt & chia bowl',
        calories: 210,
        protein: '18g',
        carbs: '20g',
        fat: '6g',
        imageUrl:
            'https://images.unsplash.com/photo-1488477181946-6428a0291777?w=400',
        allergens: 'Contains: Dairy',
        tileColorHex: 0xFFE1E8D6,
      ),
      allergens: {'Dairy'},
      dietaryTags: {'vegetarian', 'high-protein'},
      keywords: {'yogurt', 'greek yogurt', 'berries'},
    ),
    _MealTemplate(
      meal: PlannedMeal(
        id: 'm4_alt3',
        type: 'Snack',
        time: '4:15 PM',
        title: 'Banana & berry smoothie cup',
        calories: 195,
        protein: '12g',
        carbs: '32g',
        fat: '3g',
        imageUrl:
            'https://images.unsplash.com/photo-1490474418585-ba9bad8fd0ea?w=400',
        allergens: 'No declared allergens',
        tileColorHex: 0xFFF1E6B9,
      ),
      allergens: {},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian'},
      keywords: {'banana', 'berries', 'oats'},
    ),
  ];

  String get _scopeKey =>
      '${_storagePrefix}_${_authRepository?.currentScopeId ?? 'guest'}';

  OnboardingProfile get _profile =>
      _onboardingRepository?.draft ?? const OnboardingProfile();

  NutritionTargets get _targets =>
      _onboardingRepository?.effectiveTargets ??
      NutritionTargetCalculator.calculate(_profile);

  @override
  Stream<void> get changes => _changesController.stream;

  @override
  Future<void> initialize() async {
    final scopeId = _authRepository?.currentScopeId ?? 'guest';
    if (_initialized && _loadedScopeId == scopeId) return;
    _loadedScopeId = scopeId;
    await _loadFromStore();
    _initialized = true;
  }

  Future<void> _reloadFromStore() async {
    _initialized = false;
    await initialize();
    _notifyChanges();
  }

  Future<void> _loadFromStore() async {
    _plansByDate.clear();
    final raw = SharedPreferencesKeyValueStore.tryDecodeMap(
      await _store?.getString(_scopeKey),
    );
    if (raw == null) return;
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is Map<String, dynamic>) {
        _plansByDate[entry.key] = DailyMealPlan.fromJson(value);
      }
    }
  }

  Future<void> _persistToStore() async {
    final payload = <String, dynamic>{
      for (final entry in _plansByDate.entries) entry.key: entry.value.toJson(),
    };
    await _store?.setString(_scopeKey, jsonEncode(payload));
  }

  void _notifyChanges() {
    if (!_changesController.isClosed) {
      _changesController.add(null);
    }
  }

  static String _dateKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  static String _formatDate(DateTime date) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${weekdays[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<_MealTemplate> _filterTemplates(
    List<_MealTemplate> pool, {
    List<String> preferredFoods = const [],
  }) {
    final allergies = _profile.activeAllergies;
    final diets = _profile.dietaryPreferences;
    var candidates = pool
        .where((item) => item.isSafeFor(allergies) && item.matchesDiet(diets))
        .toList();
    if (candidates.isEmpty) {
      candidates = pool.where((item) => item.isSafeFor(allergies)).toList();
    }
    if (candidates.isEmpty) {
      candidates = List<_MealTemplate>.from(pool);
    }

    if (preferredFoods.isNotEmpty) {
      final lowerPrefs = preferredFoods.map((e) => e.toLowerCase()).toSet();
      candidates.sort((a, b) {
        final scoreA = a.keywords.where(lowerPrefs.contains).length;
        final scoreB = b.keywords.where(lowerPrefs.contains).length;
        return scoreB.compareTo(scoreA);
      });
    }
    return candidates;
  }

  Future<DailyMealPlan> _decorateWithLiveContext(
    DailyMealPlan base,
    DateTime date,
  ) async {
    final targets = _targets;
    final dayLogs =
        await _mealsRepository?.getMealsForDate(date) ?? const <LoggedMeal>[];

    final updatedMeals = base.meals
        .map((meal) {
          final isLogged = dayLogs.any((log) {
            if (!log.isEaten) return false;
            if (log.plannedMealId != null && log.plannedMealId == meal.id) {
              return true;
            }
            if (meal.recipeId != null &&
                log.recipeId != null &&
                log.recipeId == meal.recipeId) {
              return true;
            }
            return log.name.toLowerCase() == meal.title.toLowerCase();
          });
          return meal.copyWith(isLogged: isLogged);
        })
        .toList(growable: false);

    final nutrition = PlanNutrition.fromMeals(
      updatedMeals,
      targetCalories: targets.calories,
      targetProteinGrams: targets.proteinGrams,
      targetCarbsGrams: targets.carbsGrams,
      targetFatGrams: targets.fatGrams,
    );

    final loggedCount = updatedMeals.where((m) => m.isLogged).length;
    final wasApproved = base.statusNote.contains('Approved');
    final statusNote = updatedMeals.isEmpty
        ? 'No planned meals'
        : wasApproved
        ? '${updatedMeals.length} planned meals · Approved${loggedCount > 0 ? ' ($loggedCount logged)' : ''}'
        : loggedCount > 0
        ? '${updatedMeals.length} planned meals · $loggedCount logged'
        : '${updatedMeals.length} planned meals · Not logged';

    return DailyMealPlan(
      date: DateTime(date.year, date.month, date.day),
      formattedDate: _formatDate(date),
      isToday: _sameDay(date, DateTime.now()),
      nutrition: nutrition,
      meals: updatedMeals,
      statusNote: statusNote,
    );
  }

  /// `m1_alt1` → `m1_alt1@2026-11-30#0`. Re-scoping an already scoped id
  /// keeps only its template part.
  static String _scopedMealId(String id, String dayKey, int slotIndex) {
    final base = id.split('@').first;
    return '$base@$dayKey#$slotIndex';
  }

  DailyMealPlan _buildDefaultPlanForDate(
    DateTime date, {
    int offset = 0,
    List<String> preferredFoods = const [],
    String mealPattern = '3 meals + 1 snack',
    String? statusNote,
  }) {
    final breakfasts = _filterTemplates(
      _breakfastPool,
      preferredFoods: preferredFoods,
    );
    final lunches = _filterTemplates(
      _lunchPool,
      preferredFoods: preferredFoods,
    );
    final dinners = _filterTemplates(
      _dinnerPool,
      preferredFoods: preferredFoods,
    );
    final snacks = _filterTemplates(_snackPool, preferredFoods: preferredFoods);

    final b = breakfasts[offset % breakfasts.length].meal;
    final l = lunches[offset % lunches.length].meal;
    final d = dinners[offset % dinners.length].meal;
    final s = snacks[offset % snacks.length].meal;

    final meals = <PlannedMeal>[];
    if (mealPattern.contains('2 meals')) {
      meals.addAll([
        b,
        d,
        s,
        snacks[(offset + 1) % snacks.length].meal.copyWith(
          id: 'm4_alt_${offset}_2',
          time: '8:45 PM',
        ),
      ]);
    } else if (mealPattern == '3 meals') {
      meals.addAll([b, l, d]);
    } else {
      meals.addAll([b, l, d, s]);
    }

    // Template ids repeat across days; scope each meal to its date and slot so
    // replacing or logging one meal can never touch another day or slot. The
    // `m1`…`m4` prefix is kept because alternatives are chosen by it.
    final dayKey = _dateKey(date);
    for (var i = 0; i < meals.length; i++) {
      meals[i] = meals[i].copyWith(id: _scopedMealId(meals[i].id, dayKey, i));
    }

    final targets = _targets;
    return DailyMealPlan(
      date: DateTime(date.year, date.month, date.day),
      formattedDate: _formatDate(date),
      isToday: _sameDay(date, DateTime.now()),
      nutrition: PlanNutrition.fromMeals(
        meals,
        targetCalories: targets.calories,
        targetProteinGrams: targets.proteinGrams,
        targetCarbsGrams: targets.carbsGrams,
        targetFatGrams: targets.fatGrams,
      ),
      meals: meals,
      statusNote: statusNote ?? '${meals.length} planned meals · Not logged',
    );
  }

  @override
  Future<DailyMealPlan> getMealPlanForDate(DateTime date) async {
    await initialize();
    final key = _dateKey(date);
    final stored = _plansByDate[key];
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final dayDelta = normalizedDate.difference(normalizedToday).inDays.abs();
    final base =
        stored ??
        _buildDefaultPlanForDate(
          date,
          offset: _sameDay(date, today) ? 0 : dayDelta % 3,
          preferredFoods: _profile.favoriteFoods.toList(growable: false),
        );
    return _decorateWithLiveContext(base, date);
  }

  @override
  Future<List<DailyMealPlan>> generateAiPlan({
    required String goal,
    required DateTime startDate,
    required int durationDays,
    required List<String> availableFoods,
    required String mealPattern,
  }) async {
    await initialize();
    _draftSequence++;

    final baseOffset =
        (_breakfastIdx + _lunchIdx + _dinnerIdx + _snackIdx + 1) % 4;
    _breakfastIdx = (_breakfastIdx + 1) % _breakfastPool.length;
    _lunchIdx = (_lunchIdx + 1) % _lunchPool.length;
    _dinnerIdx = (_dinnerIdx + 1) % _dinnerPool.length;
    _snackIdx = (_snackIdx + 1) % _snackPool.length;

    final daysCount = durationDays < 1 ? 1 : durationDays;
    final preferredFoods = availableFoods.isNotEmpty
        ? availableFoods
        : _profile.favoriteFoods.toList(growable: false);

    final days = <DailyMealPlan>[];
    for (var i = 0; i < daysCount; i++) {
      // Calendar arithmetic (not Duration) keeps consecutive dates correct
      // across daylight-saving changes.
      final dayDate = DateTime(
        startDate.year,
        startDate.month,
        startDate.day + i,
      );
      final dayPlan = _buildDefaultPlanForDate(
        dayDate,
        offset: baseOffset + i,
        preferredFoods: preferredFoods,
        mealPattern: mealPattern,
      );
      // Draft ids get a generation marker so they never collide with meals
      // already planned or logged for the same date. Nothing in a draft is
      // logged yet.
      final meals = [
        for (final meal in dayPlan.meals)
          meal.copyWith(id: '${meal.id}~ai$_draftSequence', isLogged: false),
      ];
      days.add(
        dayPlan.copyWith(
          meals: meals,
          statusNote:
              'AI $daysCount-day draft · Day ${i + 1} · ${meals.length} meals',
        ),
      );
    }
    return List.unmodifiable(days);
  }

  @override
  Future<PlannedMeal> cycleAlternativeMeal(String mealId) async {
    await initialize();
    final allergies = _profile.activeAllergies;
    final diets = _profile.dietaryPreferences;
    final preferred = _profile.favoriteFoods.toList(growable: false);

    List<_MealTemplate> pool;
    int nextIndex;

    // Slot is inferred from the id: template ids start with m1…m4 and ids
    // added from Discover end with the slot name.
    final lowerId = mealId.toLowerCase();
    if (mealId.startsWith('m1') || lowerId.contains('breakfast')) {
      pool = _filterTemplates(_breakfastPool, preferredFoods: preferred);
      _breakfastIdx = (_breakfastIdx + 1) % pool.length;
      nextIndex = _breakfastIdx;
    } else if (mealId.startsWith('m2') || lowerId.contains('lunch')) {
      pool = _filterTemplates(_lunchPool, preferredFoods: preferred);
      _lunchIdx = (_lunchIdx + 1) % pool.length;
      nextIndex = _lunchIdx;
    } else if (mealId.startsWith('m3') || lowerId.contains('dinner')) {
      pool = _filterTemplates(_dinnerPool, preferredFoods: preferred);
      _dinnerIdx = (_dinnerIdx + 1) % pool.length;
      nextIndex = _dinnerIdx;
    } else {
      pool = _filterTemplates(_snackPool, preferredFoods: preferred);
      _snackIdx = (_snackIdx + 1) % pool.length;
      nextIndex = _snackIdx;
    }

    // Also include safe recipes from RecommendationsRepository if available.
    if (_recommendationsRepository != null && pool.isNotEmpty) {
      final base = pool[nextIndex].meal;
      final recs = await _recommendationsRepository.getRecommendedRecipes();
      final matchingRec = recs
          .where((Recipe r) {
            return r.isSafeFor(allergies) &&
                r.matchesDiet(diets) &&
                r.mealTypes.any(
                  (t) => t.toLowerCase() == base.type.toLowerCase(),
                );
          })
          .toList(growable: false);
      if (matchingRec.isNotEmpty && nextIndex.isOdd) {
        final r = matchingRec[nextIndex % matchingRec.length];
        return PlannedMeal(
          id: mealId,
          type: base.type,
          time: base.time,
          title: r.title,
          calories: r.calories,
          protein: r.protein.replaceAll(' ', ''),
          carbs: r.carbs.replaceAll(' ', ''),
          fat: r.fat.replaceAll(' ', ''),
          imageUrl: r.imageUrl,
          allergens: r.allergens.isEmpty
              ? 'No declared allergens'
              : 'Contains: ${r.allergens.join(', ')}',
          tileColorHex: base.tileColorHex,
          recipeId: r.id,
        );
      }
    }

    return pool[nextIndex].meal.copyWith(id: mealId);
  }

  @override
  Future<void> replaceMeal(
    DateTime date,
    String mealId,
    PlannedMeal newMeal,
  ) async {
    await initialize();
    final existing = await getMealPlanForDate(date);
    if (!existing.meals.any((m) => m.id == mealId)) {
      throw StateError('Meal $mealId is not planned for ${_dateKey(date)}.');
    }

    // Only the selected meal changes; other meals of the same type stay.
    final updatedMeals = existing.meals
        .map((m) => m.id == mealId ? newMeal.copyWith(id: mealId) : m)
        .toList(growable: false);

    _plansByDate[_dateKey(date)] = existing.copyWith(
      meals: updatedMeals,
      nutrition: _nutritionFor(updatedMeals),
    );
    await _persistToStore();
    _notifyChanges();
  }

  @override
  Future<void> addMealToDate(DateTime date, PlannedMeal meal) async {
    await initialize();
    final existing = await getMealPlanForDate(date);
    final updatedMeals = List<PlannedMeal>.from(existing.meals)..add(meal);
    final targets = _targets;
    final key = _dateKey(date);
    _plansByDate[key] = existing.copyWith(
      meals: updatedMeals,
      nutrition: PlanNutrition.fromMeals(
        updatedMeals,
        targetCalories: targets.calories,
        targetProteinGrams: targets.proteinGrams,
        targetCarbsGrams: targets.carbsGrams,
        targetFatGrams: targets.fatGrams,
      ),
      statusNote: '${updatedMeals.length} planned meals · Updated',
    );
    await _persistToStore();
    _notifyChanges();
  }

  @override
  Future<void> approvePlan(List<DailyMealPlan> days) async {
    await initialize();
    if (days.isEmpty) return;
    for (final day in days) {
      _plansByDate[_dateKey(day.date)] = day.copyWith(
        nutrition: _nutritionFor(day.meals),
        statusNote: '${day.meals.length} planned meals · Approved',
      );
    }
    await _persistToStore();
    _notifyChanges();
  }

  PlanNutrition _nutritionFor(List<PlannedMeal> meals) {
    final targets = _targets;
    return PlanNutrition.fromMeals(
      meals,
      targetCalories: targets.calories,
      targetProteinGrams: targets.proteinGrams,
      targetCarbsGrams: targets.carbsGrams,
      targetFatGrams: targets.fatGrams,
    );
  }

  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    _mealsSub?.cancel();
    _changesController.close();
  }
}
