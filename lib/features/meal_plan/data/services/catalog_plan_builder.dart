import '../../../recommendations/domain/entities/recipe.dart';
import '../../domain/entities/planned_meal.dart';

/// Picks real catalog recipes for the slots of a draft day so the day
/// approaches the user's calorie and macro targets without repeating a
/// recipe. Pure and deterministic.
abstract final class CatalogPlanBuilder {
  /// Share of the day's targets each slot should carry.
  static const _share = {
    'Breakfast': 0.25,
    'Lunch': 0.35,
    'Dinner': 0.30,
    'Snack': 0.10,
  };

  static const _time = {
    'Breakfast': '8:00 AM',
    'Lunch': '1:00 PM',
    'Dinner': '7:00 PM',
    'Snack': '4:30 PM',
  };

  static const _color = {
    'Breakfast': 0xFFF1E6B9,
    'Lunch': 0xFFE1E8D6,
    'Dinner': 0xFFF2D7C8,
    'Snack': 0xFFE1E8D6,
  };

  /// `m1`…`m4` prefixes are how alternatives find the slot of a meal id.
  static const _prefix = {
    'Breakfast': 'm1',
    'Lunch': 'm2',
    'Dinner': 'm3',
    'Snack': 'm4',
  };

  static String timeFor(String slot) => _time[slot] ?? '12:00 PM';

  /// Slots of a day for a meal pattern ("3 meals + 1 snack", "3 meals", or
  /// "2 meals + 2 snacks").
  static List<String> slotsFor(String mealPattern) {
    if (mealPattern.contains('2 meals')) {
      return const ['Breakfast', 'Dinner', 'Snack', 'Snack'];
    }
    if (mealPattern == '3 meals') return const ['Breakfast', 'Lunch', 'Dinner'];
    return const ['Breakfast', 'Lunch', 'Dinner', 'Snack'];
  }

  /// The recipes for [slot], best first: closest to the slot's share of the
  /// calories, enough protein, foods the user listed, and recipes not in
  /// [usedIds] before those already in the plan. [slots] is the whole day (to
  /// split the targets). Empty when the catalog has none for that slot.
  static List<Recipe> rank(
    List<Recipe> recipes, {
    required String slot,
    required List<String> slots,
    required int targetCalories,
    required int targetProtein,
    Set<String> usedIds = const {},
    Set<String> preferredFoods = const {},
  }) {
    final pool = [
      for (final r in recipes)
        if (r.mealTypes.any((t) => t.toLowerCase() == slot.toLowerCase())) r,
    ];
    if (pool.isEmpty) return const [];

    var totalShare = 0.0;
    for (final s in slots) {
      totalShare += _share[s] ?? 0.25;
    }
    final share = (_share[slot] ?? 0.25) / (totalShare == 0 ? 1 : totalShare);
    final wantCalories = targetCalories * share;
    final wantProtein = targetProtein * share;
    final foods = preferredFoods.map((f) => f.toLowerCase()).toSet();

    double score(Recipe r) {
      var points = 0.0;
      if (wantCalories > 0) {
        points -= (r.calories - wantCalories).abs() / wantCalories * 100;
      }
      if (wantProtein > 0) {
        final short = wantProtein - r.proteinGrams;
        if (short > 0) points -= short / wantProtein * 30;
      }
      if (foods.isNotEmpty && _mentionsAny(r, foods)) points += 15;
      if (usedIds.contains(r.id)) points -= 300;
      return points;
    }

    final scored =
        [for (var i = 0; i < pool.length; i++) (pool[i], score(pool[i]), i)]
          ..sort(
            (a, b) =>
                b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$3.compareTo(b.$3),
          );
    return [for (final item in scored) item.$1];
  }

  /// The best recipe for [slot] among [recipes], or `null` when the catalog
  /// has none for that slot. Near-equal best options rotate with [variant], so
  /// neighbouring days differ.
  static Recipe? pick(
    List<Recipe> recipes, {
    required String slot,
    required List<String> slots,
    required int targetCalories,
    required int targetProtein,
    Set<String> usedIds = const {},
    Set<String> preferredFoods = const {},
    int variant = 0,
  }) {
    final ranked = rank(
      recipes,
      slot: slot,
      slots: slots,
      targetCalories: targetCalories,
      targetProtein: targetProtein,
      usedIds: usedIds,
      preferredFoods: preferredFoods,
    );
    if (ranked.isEmpty) return null;
    final fresh = [
      for (final r in ranked)
        if (!usedIds.contains(r.id)) r,
    ];
    if (fresh.isEmpty) return ranked.first;
    // Rotate among the leading unused options (at most three), so a week of
    // plans does not repeat the same meal every day.
    final window = fresh.take(3).toList();
    return window[variant.abs() % window.length];
  }

  /// Recipes for every slot of [slots], chosen together so the day's total
  /// approaches the calorie target first, then protein, carbs, and fat
  /// (owner request, 2026-12-03). Over and under both count. A slot the
  /// catalog has no recipe for is `null`.
  ///
  /// Each slot offers its leading candidates from [rank]; every
  /// combination of them is scored and near-equal best days rotate with
  /// [variant], so neighbouring days differ. Recipes are fixed portions, so
  /// the result is the closest combination, not an exact match.
  static List<Recipe?> pickDay(
    List<Recipe> recipes, {
    required List<String> slots,
    required int targetCalories,
    required int targetProtein,
    int targetCarbs = 0,
    int targetFat = 0,
    Set<String> usedIds = const {},
    Set<String> preferredFoods = const {},
    int variant = 0,
  }) {
    final foods = preferredFoods.map((f) => f.toLowerCase()).toSet();
    final candidates = <List<Recipe>>[];
    for (final slot in slots) {
      final ranked = rank(
        recipes,
        slot: slot,
        slots: slots,
        targetCalories: targetCalories,
        targetProtein: targetProtein,
        usedIds: usedIds,
        preferredFoods: preferredFoods,
      );
      // Unused recipes rank first; used ones stay as a last resort.
      candidates.add(ranked.take(_candidatesPerSlot).toList());
    }

    double deviation(int value, int target) =>
        target <= 0 ? 0 : (value - target).abs() / target * 100;

    double score(List<Recipe?> day) {
      var calories = 0, protein = 0, carbs = 0, fat = 0;
      var points = 0.0;
      final ids = <String>{};
      for (final r in day) {
        if (r == null) continue;
        calories += r.calories;
        protein += r.proteinGrams;
        carbs += r.carbsGrams;
        fat += r.fatGrams;
        // A recipe from an earlier day, or twice in one day, only when
        // nothing else is left.
        if (usedIds.contains(r.id)) points += 200;
        if (!ids.add(r.id)) points += 300;
        if (foods.isNotEmpty && _mentionsAny(r, foods)) points -= 3;
      }
      return points +
          3 * deviation(calories, targetCalories) +
          deviation(protein, targetProtein) +
          deviation(carbs, targetCarbs) +
          deviation(fat, targetFat);
    }

    final scored = <(List<Recipe?>, double)>[];
    void build(int slot, List<Recipe?> day) {
      if (slot == slots.length) {
        scored.add((List.of(day), score(day)));
        return;
      }
      final options = candidates[slot];
      if (options.isEmpty) {
        build(slot + 1, [...day, null]);
        return;
      }
      for (final r in options) {
        build(slot + 1, [...day, r]);
      }
    }

    build(0, const []);
    // A stable sort keeps the rank order between equal scores.
    final ordered =
        [
          for (var i = 0; i < scored.length; i++)
            (scored[i].$1, scored[i].$2, i),
        ]..sort(
          (a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3),
        );
    final best = ordered.first.$2;
    final window = [
      for (final day in ordered.take(3))
        if (day.$2 - best <= _nearBestPoints) day.$1,
    ];
    return window[variant.abs() % window.length];
  }

  /// Candidates per slot that [pickDay] combines.
  static const _candidatesPerSlot = 6;

  /// Days within this many points of the best one rotate with the variant.
  static const _nearBestPoints = 5.0;

  static bool _mentionsAny(Recipe r, Set<String> foods) {
    final text = [
      r.title,
      for (final i in r.ingredients) i.name,
    ].join(' ').toLowerCase();
    return foods.any(text.contains);
  }

  /// A planned meal for [slot] backed by [recipe].
  static PlannedMeal plannedMeal(
    Recipe recipe, {
    required String slot,
    String? time,
    String? id,
  }) => PlannedMeal(
    id: id ?? '${_prefix[slot] ?? 'm4'}_cat_${recipe.id}',
    type: slot,
    time: time ?? timeFor(slot),
    title: recipe.title,
    calories: recipe.calories,
    protein: recipe.protein.replaceAll(' ', ''),
    carbs: recipe.carbs.replaceAll(' ', ''),
    fat: recipe.fat.replaceAll(' ', ''),
    imageUrl: recipe.imageUrl,
    allergens: recipe.allergens.isEmpty
        ? 'No declared allergens'
        : 'Contains: ${recipe.allergens.join(', ')}',
    tileColorHex: _color[slot] ?? 0xFFE1E8D6,
    recipeId: recipe.id,
  );
}
