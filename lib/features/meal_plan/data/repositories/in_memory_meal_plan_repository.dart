import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../../core/storage/user_scope_gate.dart';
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
import '../../../../core/utils/allergens.dart';
import '../../domain/entities/planned_recipe_details.dart';
import '../datasources/meal_plans_remote_data_source.dart';
import '../datasources/plan_recipes_remote_data_source.dart';
import '../services/catalog_plan_builder.dart';

/// Persistent, preference-aware implementation of [MealPlanRepository].
///
/// Day plans come from [remote] (Firestore `mealPlans`, per account and
/// synced across devices) when it is given; otherwise they are stored in
/// [store] on this device. Without a signed-in account, plans with a remote
/// source stay in memory only. Plans belong to the account they were loaded
/// for: a change started for one account is never applied to another.
class InMemoryMealPlanRepository implements MealPlanRepository {
  InMemoryMealPlanRepository({
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
    OnboardingRepository? onboardingRepository,
    MealsRepository? mealsRepository,
    RecommendationsRepository? recommendationsRepository,
    MealPlansRemoteDataSource? remote,
    PlanRecipesRemoteDataSource? planRecipes,
    this.firstSnapshotTimeout = const Duration(seconds: 10),
  }) : _store = store,
       _planRecipes = planRecipes,
       _authRepository = authRepository,
       _onboardingRepository = onboardingRepository,
       _mealsRepository = mealsRepository,
       _recommendationsRepository = recommendationsRepository,
       _remote = remote {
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
  final MealPlansRemoteDataSource? _remote;

  /// Recipes the AI writes for generated plans; null in tests and offline.
  final PlanRecipesRemoteDataSource? _planRecipes;

  /// Longest wait for the first remote plans of an account; after it the
  /// plans start empty and fill in when Firestore answers.
  final Duration firstSnapshotTimeout;

  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  static const _guestScope = 'guest';

  StreamSubscription<dynamic>? _authSub;
  StreamSubscription<dynamic>? _profileSub;
  StreamSubscription<void>? _mealsSub;
  StreamSubscription<Map<String, DailyMealPlan>>? _remoteSub;

  final Map<String, DailyMealPlan> _plansByDate = {};
  int _draftSequence = 0;
  late final UserScopeGate _gate = UserScopeGate(() => _currentScope);

  String get _currentScope => _authRepository?.currentScopeId ?? _guestScope;

  /// Titles each planned meal has shown through "Generate new meal".
  final Map<String, Set<String>> _shownForMeal = {};

  static String _titleKey(String title) => title.trim().toLowerCase();

  /// Presses of "Generate new meal" per slot, to alternate AI and catalog.
  final Map<String, int> _aiAlternativeTurn = {};

  /// Titles of AI meals already offered, so the AI writes new ones.
  final List<String> _aiTitlesOffered = [];

  static String _keyFor(String scope) => '${_storagePrefix}_$scope';

  OnboardingProfile get _profile =>
      _onboardingRepository?.draft ?? const OnboardingProfile();

  NutritionTargets get _targets =>
      _onboardingRepository?.effectiveTargets ??
      NutritionTargetCalculator.calculate(_profile);

  @override
  Stream<void> get changes => _changesController.stream;

  @override
  Future<void> initialize() => _gate.ensureLoaded(_load);

  /// Ensures the plans belong to the signed-in account and returns its
  /// scope. Callers must change [_plansByDate] before their next `await`.
  Future<String> _ready() => _gate.ensureLoaded(_load);

  Future<void> _reloadFromStore() async {
    _gate.invalidate();
    await initialize();
    _notifyChanges();
  }

  Future<void Function()> _load(String scope) async {
    if (_remote != null) return _watchRemote(scope);
    final raw = SharedPreferencesKeyValueStore.tryDecodeMap(
      await _store?.getString(_keyFor(scope)),
    );
    return () {
      _plansByDate.clear();
      if (raw == null) return;
      for (final entry in raw.entries) {
        final value = entry.value;
        if (value is Map<String, dynamic>) {
          _plansByDate[entry.key] = DailyMealPlan.fromJson(value);
        }
      }
    };
  }

  /// Follows [scope]'s plans in Firestore, replacing any previous account's
  /// subscription. Resolves with the first plans (cached or from the server,
  /// or none after [firstSnapshotTimeout]); later plans, such as edits on
  /// another device, are applied while [scope] is still loaded.
  Future<void Function()> _watchRemote(String scope) async {
    final remote = _remote!;
    await _remoteSub?.cancel();
    _remoteSub = null;
    if (scope == _guestScope) return _plansByDate.clear;

    Map<String, DailyMealPlan>? latest;
    final first = Completer<void>();
    _remoteSub = remote
        .watchPlans(scope)
        .listen(
          (plans) {
            latest = plans;
            if (!first.isCompleted) first.complete();
            // Once loaded (also after a timeout), apply plans directly.
            if (_gate.loadedScope == scope) {
              _replacePlans(plans);
              _notifyChanges();
            }
          },
          // A rejected listen (for example rules not deployed) keeps the
          // current plans; loading still completes.
          onError: (Object _) {
            if (!first.isCompleted) first.complete();
          },
        );
    await first.future.timeout(firstSnapshotTimeout, onTimeout: () {});
    return () => _replacePlans(latest ?? const {});
  }

  void _replacePlans(Map<String, DailyMealPlan> plans) {
    _plansByDate
      ..clear()
      ..addAll(plans);
  }

  /// Throws when the account changed after [scope]'s operation started, so
  /// one account's plan is never written for another.
  void _checkStillLoaded(String scope) {
    if (_gate.loadedScope != scope || _currentScope != scope) {
      throw StateError('The account changed while the plan was updated.');
    }
  }

  /// Saves the days [dateKeys] of [scope]: on this device (all plans,
  /// encoded before any `await`), or in Firestore without waiting for the
  /// server (sent when online; a rejected write is rolled back by Firestore
  /// and the subscription restores the plans).
  Future<void> _persist(String scope, Iterable<String> dateKeys) async {
    final remote = _remote;
    if (remote != null) {
      if (scope == _guestScope) return;
      final plans = [for (final key in dateKeys) ?_plansByDate[key]];
      unawaited(remote.savePlans(scope, plans).catchError((Object _) {}));
      return;
    }
    final payload = <String, dynamic>{
      for (final entry in _plansByDate.entries) entry.key: entry.value.toJson(),
    };
    await _store?.setString(_keyFor(scope), jsonEncode(payload));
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

  /// A plan for [date] made of catalog [recipes] that approach the user's
  /// targets; a slot the catalog cannot fill is left out. With no recipes the
  /// day is empty. Nothing here is invented: every meal is a catalog recipe.
  DailyMealPlan _catalogPlanForDate(
    DateTime date, {
    required List<Recipe> recipes,
    int variant = 0,
    Set<String> preferredFoods = const {},
    Set<String> usedRecipeIds = const {},
    String mealPattern = '3 meals + 1 snack',
    String? statusNote,
  }) {
    final targets = _targets;
    final slots = CatalogPlanBuilder.slotsFor(mealPattern);
    final dayKey = _dateKey(date);
    // The day is chosen as one combination so its total approaches every
    // target, not slot by slot (owner request, 2026-12-03).
    // Extra snacks may be added when the meals alone stay short of the
    // targets (owner report, 2026-12-03).
    final day = CatalogPlanBuilder.planDay(
      recipes,
      slots: slots,
      targetCalories: targets.calories,
      targetProtein: targets.proteinGrams,
      targetCarbs: targets.carbsGrams,
      targetFat: targets.fatGrams,
      usedIds: usedRecipeIds,
      preferredFoods: preferredFoods,
      variant: variant,
    );
    final plannedSlots = day.slots;
    final picks = day.picks;
    final meals = <PlannedMeal>[];
    for (var i = 0; i < plannedSlots.length; i++) {
      final pick = picks[i];
      if (pick == null) continue;
      final recipe = pick.recipe;
      final snacksBefore = meals.where((m) => m.type == 'Snack').length;
      final base = CatalogPlanBuilder.plannedMeal(
        recipe,
        slot: plannedSlots[i],
        // Later snacks in the day go in the evening, then mid-morning.
        time: plannedSlots[i] == 'Snack' && snacksBefore > 0
            ? _laterSnackTimes[(snacksBefore - 1) % _laterSnackTimes.length]
            : null,
        servings: pick.servings,
      );
      // Ids are scoped to the date and slot so replacing or logging one meal
      // never touches another day or slot. The `m1`...`m4` prefix is how
      // alternatives find the slot.
      meals.add(
        base.copyWith(id: _scopedMealId(base.id, dayKey, meals.length)),
      );
    }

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
      statusNote:
          statusNote ??
          (meals.isEmpty
              ? 'No planned meals'
              : '${meals.length} planned meals · Not logged'),
    );
  }

  /// Times of the second and third snack of a day.
  static const _laterSnackTimes = ['8:45 PM', '11:00 AM'];

  /// Longest wait for the recipe catalog when checking a template's recipe.
  static const _catalogLookupTimeout = Duration(seconds: 3);

  @override
  Future<DailyMealPlan> getMealPlanForDate(DateTime date) async {
    await initialize();
    final key = _dateKey(date);
    // A day the user has not planned stays empty: plans come only from
    // Generate plan, approved meals, or meals added to the day. A new account
    // therefore starts with no plan (owner request, 2026-12-03).
    final base =
        _plansByDate[key] ?? _catalogPlanForDate(date, recipes: const []);
    return _decorateWithLiveContext(base, date);
  }

  /// Catalog recipes that are safe for the user's allergies and, when any
  /// match, their diet. Empty when no catalog is configured or reachable.
  Future<List<Recipe>> _safeCatalogRecipes() async {
    final catalog = _recommendationsRepository;
    if (catalog == null) return const [];
    try {
      final all = await catalog.getRecommendedRecipes().timeout(
        _catalogLookupTimeout,
      );
      final safe = all.where((r) => r.isSafeFor(_profile.activeAllergies));
      final diets = _profile.dietaryPreferences;
      final matching = safe.where((r) => r.matchesDiet(diets)).toList();
      return matching.isNotEmpty ? matching : safe.toList();
    } on Object {
      return const [];
    }
  }

  /// Longest wait for the AI to write plan recipes before the plan is made
  /// from the catalog alone.
  static const _aiRecipesTimeout = Duration(seconds: 50);

  /// Recipes the AI writes for the plan's slots, safe for the user's
  /// allergies (checked again here from the ingredient names). Empty when
  /// the AI is not available.
  Future<List<Recipe>> _aiPlanRecipes({
    required List<String> slots,
    required int days,
    required List<Recipe> catalog,
    List<PlanRecipeSlot>? exactSlots,
    List<String> extraAvoidTitles = const [],
  }) async {
    final source = _planRecipes;
    if (source == null || slots.isEmpty) return const [];
    final targets = _targets;
    final profile = _profile;
    // About half of the meals, slot types in turn, at most eight.
    final wanted = ((slots.length * days) / 2).ceil().clamp(
      1,
      PlanRecipesRequest.maxSlots,
    );
    final request = PlanRecipesRequest(
      slots:
          exactSlots ??
          [
            for (var n = 0; n < wanted; n++)
              PlanRecipeSlot(
                mealType: slots[(2 * n + 1) % slots.length],
                calories:
                    (targets.calories *
                            CatalogPlanBuilder.shareOf(
                              slots[(2 * n + 1) % slots.length],
                              slots,
                            ))
                        .round(),
                proteinGrams:
                    (targets.proteinGrams *
                            CatalogPlanBuilder.shareOf(
                              slots[(2 * n + 1) % slots.length],
                              slots,
                            ))
                        .round(),
              ),
          ],
      dietaryPreferences: profile.dietaryPreferences
          .where((d) => d != 'No preference')
          .toList(),
      allergies: profile.activeAllergies.toList(),
      favoriteFoods: profile.favoriteFoods.toList(),
      avoidTitles: [
        ...extraAvoidTitles.reversed.take(20),
        for (final r in catalog) r.title,
      ],
    );
    try {
      final recipes = await source
          .recipesFor(request)
          .timeout(_aiRecipesTimeout);
      final allergies = profile.activeAllergies;
      return [
        for (final r in recipes)
          if (!Allergens.conflicts(r.allergens, allergies) &&
              Allergens.mentioned([
                r.title,
                for (final i in r.ingredients) i.name,
              ], allergies).isEmpty)
            r,
      ];
    } on Object {
      return const [];
    }
  }

  /// One AI-written meal for [slot], portioned to the slot's share of the
  /// targets; null when the AI cannot give a safe one.
  Future<PlannedMeal?> _aiAlternative(
    String slot,
    List<Recipe> catalog, {
    Set<String> shown = const {},
  }) async {
    const daySlots = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];
    final share = CatalogPlanBuilder.shareOf(slot, daySlots);
    final targets = _targets;
    final aim = (targets.calories * share).round();
    final pool = await _aiPlanRecipes(
      slots: [slot],
      days: 1,
      catalog: catalog,
      exactSlots: [
        PlanRecipeSlot(
          mealType: slot,
          calories: aim,
          proteinGrams: (targets.proteinGrams * share).round(),
        ),
      ],
      extraAvoidTitles: [..._aiTitlesOffered, ...shown],
    );
    for (final recipe in pool) {
      if (recipe.calories <= 0 ||
          shown.contains(_titleKey(recipe.title)) ||
          _aiTitlesOffered.any(
            (t) => _titleKey(t) == _titleKey(recipe.title),
          )) {
        continue;
      }
      final servings = _portionFor(recipe.calories, aim);
      if ((recipe.calories * servings - aim).abs() > aim * .25) continue;
      _aiTitlesOffered.add(recipe.title);
      return _aiPlannedMeal(recipe, slot: slot, servings: servings);
    }
    return null;
  }

  /// A planned meal for an AI-written [recipe], keeping its recipe.
  PlannedMeal _aiPlannedMeal(
    Recipe recipe, {
    required String slot,
    String? time,
    double servings = 1,
  }) =>
      CatalogPlanBuilder.plannedMeal(
        recipe,
        slot: slot,
        time: time,
        servings: servings,
      ).copyWith(
        aiRecipe: PlannedRecipeDetails(
          description: recipe.description,
          servings: recipe.servings ?? 1,
          ingredients: [
            for (final i in recipe.ingredients)
              PlannedIngredient(name: i.name, amount: i.amount),
          ],
          steps: [for (final step in recipe.steps) step.description],
          allergens: recipe.allergens,
        ),
      );

  /// Whether an AI recipe fits [slot]: its own meal type, or any main meal
  /// for a main slot (the AI wrote it for one of the plan's slots).
  static bool _suitsSlot(Recipe recipe, String slot) {
    if (recipe.mealTypes.contains(slot)) return true;
    final snackRecipe =
        recipe.mealTypes.isNotEmpty &&
        recipe.mealTypes.every((t) => t == 'Snack');
    return slot != 'Snack' && !snackRecipe;
  }

  /// Servings (½ to 2, in halves) closest to [targetCalories].
  static double _portionFor(int recipeCalories, int targetCalories) {
    final exact = targetCalories / recipeCalories;
    return ((exact * 2).round() / 2).clamp(.5, 2.0);
  }

  /// [day] with some catalog meals swapped for AI-written ones: alternate
  /// slots (so days differ), each with an unused AI recipe for that meal type
  /// whose calories are within 35% of the meal it replaces, so the day still
  /// meets its targets.
  DailyMealPlan _mixAiMeals(
    DailyMealPlan day,
    List<Recipe> pool,
    Set<String> usedAiIds, {
    required int dayIndex,
  }) {
    if (pool.isEmpty || day.meals.isEmpty) return day;
    final meals = [...day.meals];
    for (var k = 0; k < meals.length; k++) {
      if ((dayIndex + k).isEven) continue;
      final current = meals[k];
      Recipe? best;
      var bestServings = 1.0;
      var bestGap = double.infinity;
      for (final recipe in pool) {
        if (usedAiIds.contains(recipe.id) ||
            recipe.calories <= 0 ||
            !_suitsSlot(recipe, current.type)) {
          continue;
        }
        // A portion of ½ to 2 servings (in halves) brings it close to the
        // meal it replaces, so a good recipe is not dropped for its size
        // (owner report, 2026-12-04).
        final servings = _portionFor(recipe.calories, current.calories);
        final gap = (recipe.calories * servings - current.calories).abs();
        if (gap > current.calories * .25) continue;
        if (gap < bestGap) {
          best = recipe;
          bestServings = servings;
          bestGap = gap;
        }
      }
      if (best == null) continue;
      usedAiIds.add(best.id);
      final base = _aiPlannedMeal(
        best,
        slot: current.type,
        time: current.time,
        servings: bestServings,
      );
      meals[k] = base.copyWith(
        id: _scopedMealId(base.id, _dateKey(day.date), k),
      );
    }
    final targets = _targets;
    return day.copyWith(
      meals: meals,
      nutrition: PlanNutrition.fromMeals(
        meals,
        targetCalories: targets.calories,
        targetProteinGrams: targets.proteinGrams,
        targetCarbsGrams: targets.carbsGrams,
        targetFatGrams: targets.fatGrams,
      ),
    );
  }

  @override
  Future<List<DailyMealPlan>> generateAiPlan({
    required String goal,
    required DateTime startDate,
    required int durationDays,
    required List<String> availableFoods,
    required String mealPattern,
    bool includeAiRecipes = false,
  }) async {
    await initialize();
    _draftSequence++;

    final recipes = await _safeCatalogRecipes();
    if (recipes.isEmpty) {
      // Without the catalog there is nothing to plan.
      throw StateError('The recipe catalog is unavailable.');
    }

    final daysCount = durationDays < 1 ? 1 : durationDays;
    // The catalog is small, so the AI writes some meals too (owner request,
    // 2026-12-04). Without them the plan is the catalog's alone.
    final aiPool = includeAiRecipes
        ? await _aiPlanRecipes(
            slots: CatalogPlanBuilder.slotsFor(mealPattern),
            days: daysCount,
            catalog: recipes,
          )
        : <Recipe>[];
    final usedAiIds = <String>{};
    final preferredFoods =
        (availableFoods.isNotEmpty
                ? availableFoods
                : _profile.favoriteFoods.toList(growable: false))
            .toSet();

    final usedRecipeIds = <String>{};
    final days = <DailyMealPlan>[];
    for (var i = 0; i < daysCount; i++) {
      // Calendar arithmetic (not Duration) keeps consecutive dates correct
      // across daylight-saving changes.
      final dayDate = DateTime(
        startDate.year,
        startDate.month,
        startDate.day + i,
      );
      final catalogDay = _catalogPlanForDate(
        dayDate,
        recipes: recipes,
        variant: i,
        preferredFoods: preferredFoods,
        usedRecipeIds: usedRecipeIds,
        mealPattern: mealPattern,
      );
      final dayPlan = _mixAiMeals(catalogDay, aiPool, usedAiIds, dayIndex: i);
      for (final meal in dayPlan.meals) {
        final id = meal.recipeId;
        if (id != null) usedRecipeIds.add(id);
      }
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
              '${aiPool.isEmpty ? 'Catalog' : 'Catalog + AI'} $daysCount-day '
              'draft · Day ${i + 1} · ${meals.length} meals',
        ),
      );
    }
    return List.unmodifiable(days);
  }

  @override
  Future<PlannedMeal> cycleAlternativeMeal(
    String mealId, {
    bool includeAiRecipes = false,
    String? currentTitle,
  }) async {
    await initialize();

    // The slot is inferred from the id: catalog meals start with m1...m4 and
    // ids added from Discover end with the slot name.
    final lowerId = mealId.toLowerCase();
    final String slot;
    if (mealId.startsWith('m1') || lowerId.contains('breakfast')) {
      slot = 'Breakfast';
    } else if (mealId.startsWith('m2') || lowerId.contains('lunch')) {
      slot = 'Lunch';
    } else if (mealId.startsWith('m3') || lowerId.contains('dinner')) {
      slot = 'Dinner';
    } else {
      slot = 'Snack';
    }

    final targets = _targets;
    final catalog = await _safeCatalogRecipes();

    // Everything this meal has shown, so it never goes back to one (owner
    // report, 2026-12-04: Taameya → AI meal → Taameya again). The recipe in
    // the id is only the first one planned there.
    final shown = _shownForMeal.putIfAbsent(mealId, () => <String>{});
    if (currentTitle != null) shown.add(_titleKey(currentTitle));
    final firstId = RegExp(r'_cat_([^@~]+)').firstMatch(mealId)?.group(1);
    for (final recipe in catalog) {
      if (recipe.id == firstId) shown.add(_titleKey(recipe.title));
    }

    // Every other press asks the AI for a meal that fits the slot's share of
    // the user's targets (owner request, 2026-12-04); if it cannot answer,
    // the catalog's next meal is used.
    if (includeAiRecipes) {
      final turn = _aiAlternativeTurn[slot] ?? 0;
      _aiAlternativeTurn[slot] = turn + 1;
      if (turn.isEven) {
        final aiMeal = await _aiAlternative(slot, catalog, shown: shown);
        if (aiMeal != null) {
          shown.add(_titleKey(aiMeal.title));
          return aiMeal.copyWith(id: mealId);
        }
      }
    }

    final ranked = CatalogPlanBuilder.rank(
      catalog,
      slot: slot,
      slots: const ['Breakfast', 'Lunch', 'Dinner', 'Snack'],
      targetCalories: targets.calories,
      targetProtein: targets.proteinGrams,
      preferredFoods: _profile.favoriteFoods.toSet(),
    );
    if (ranked.isEmpty) {
      throw StateError('No catalog meal is available for $slot.');
    }

    // The best catalog meal not shown yet; once all were shown, start over
    // (still never the meal on screen).
    var fresh = [
      for (final r in ranked)
        if (!shown.contains(_titleKey(r.title))) r,
    ];
    if (fresh.isEmpty) {
      shown
        ..clear()
        ..addAll([if (currentTitle != null) _titleKey(currentTitle)]);
      fresh = [
        for (final r in ranked)
          if (!shown.contains(_titleKey(r.title))) r,
      ];
    }
    final next = fresh.isEmpty ? ranked.first : fresh.first;
    shown.add(_titleKey(next.title));

    return CatalogPlanBuilder.plannedMeal(
      next,
      slot: slot,
    ).copyWith(id: mealId);
  }

  @override
  Future<void> replaceMeal(
    DateTime date,
    String mealId,
    PlannedMeal newMeal,
  ) async {
    final scope = await _ready();
    final existing = await getMealPlanForDate(date);
    _checkStillLoaded(scope);
    if (!existing.meals.any((m) => m.id == mealId)) {
      throw StateError('Meal $mealId is not planned for ${_dateKey(date)}.');
    }

    // Only the selected meal changes; other meals of the same type stay.
    final updatedMeals = existing.meals
        .map((m) => m.id == mealId ? newMeal.copyWith(id: mealId) : m)
        .toList(growable: false);

    final key = _dateKey(date);
    _plansByDate[key] = existing.copyWith(
      meals: updatedMeals,
      nutrition: _nutritionFor(updatedMeals),
    );
    await _persist(scope, [key]);
    _notifyChanges();
  }

  @override
  Future<void> addMealToDate(DateTime date, PlannedMeal meal) async {
    final scope = await _ready();
    final existing = await getMealPlanForDate(date);
    _checkStillLoaded(scope);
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
    await _persist(scope, [key]);
    _notifyChanges();
  }

  @override
  Future<void> copyDay(DateTime from, List<DateTime> to) async {
    final scope = await _ready();
    final source = _plansByDate[_dateKey(from)];
    if (source == null || source.meals.isEmpty) {
      throw StateError('Nothing is planned on that day.');
    }
    final keys = <String>[];
    for (final date in to) {
      final key = _dateKey(date);
      // Ids are scoped to the new day, so logging one day never ticks
      // another.
      final meals = [
        for (var i = 0; i < source.meals.length; i++)
          source.meals[i].copyWith(
            id: _scopedMealId(source.meals[i].id, key, i),
            isLogged: false,
          ),
      ];
      _plansByDate[key] = DailyMealPlan(
        date: DateTime(date.year, date.month, date.day),
        formattedDate: _formatDate(date),
        isToday: _sameDay(date, DateTime.now()),
        nutrition: _nutritionFor(meals),
        meals: meals,
        statusNote: '${meals.length} planned meals · Copied',
      );
      keys.add(key);
    }
    _checkStillLoaded(scope);
    await _persist(scope, keys);
    _notifyChanges();
  }

  @override
  Future<void> approvePlan(List<DailyMealPlan> days) async {
    final scope = await _ready();
    if (days.isEmpty) return;
    final keys = <String>[];
    for (final day in days) {
      final key = _dateKey(day.date);
      keys.add(key);
      _plansByDate[key] = day.copyWith(
        nutrition: _nutritionFor(day.meals),
        statusNote: '${day.meals.length} planned meals · Approved',
      );
    }
    await _persist(scope, keys);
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
    _remoteSub?.cancel();
    _changesController.close();
  }
}
