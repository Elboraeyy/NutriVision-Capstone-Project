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

  /// Share of the day's targets [slot] carries in a day of [slots].
  static double shareOf(String slot, List<String> slots) {
    final total = slots.fold<double>(0, (sum, s) => sum + (_share[s] ?? .1));
    return total <= 0 ? 0 : (_share[slot] ?? .1) / total;
  }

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

  /// Recipes and portions for every slot of [slots], chosen together so the
  /// day's total approaches the calorie target first, then protein, carbs,
  /// and fat (owner request, 2026-12-03). Over and under both count. A slot
  /// the catalog has no recipe for is `null`.
  ///
  /// Each slot offers its leading candidates from [rank]; every
  /// combination of them is scored with its best portions (0.5 to 2
  /// servings, one serving preferred) and near-equal best days rotate with
  /// [variant], so neighbouring days differ.
  static List<CatalogPick?> pickDay(
    List<Recipe> recipes, {
    required List<String> slots,
    required int targetCalories,
    required int targetProtein,
    int targetCarbs = 0,
    int targetFat = 0,
    Set<String> usedIds = const {},
    Set<String> preferredFoods = const {},
    int variant = 0,
  }) => _scoreDay(
    recipes,
    slots: slots,
    targetCalories: targetCalories,
    targetProtein: targetProtein,
    targetCarbs: targetCarbs,
    targetFat: targetFat,
    usedIds: usedIds,
    preferredFoods: preferredFoods,
    variant: variant,
  ).$1;

  /// [pickDay] for [slots], or with up to two extra snacks when the meals
  /// alone stay well short of the calorie or protein target (owner report,
  /// 2026-12-03). An extra snack is kept only when it brings the day clearly
  /// closer; the result says which slots were planned.
  static CatalogDay planDay(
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
    (List<CatalogPick?>, double) score(List<String> forSlots) => _scoreDay(
      recipes,
      slots: forSlots,
      targetCalories: targetCalories,
      targetProtein: targetProtein,
      targetCarbs: targetCarbs,
      targetFat: targetFat,
      usedIds: usedIds,
      preferredFoods: preferredFoods,
      variant: variant,
    );

    var bestSlots = slots;
    var best = score(slots);
    var bestPoints = best.$2;
    final hasSnacks = recipes.any(
      (r) => r.mealTypes.any((t) => t.toLowerCase() == 'snack'),
    );
    if (!hasSnacks) return CatalogDay(bestSlots, best.$1);

    bool short(List<CatalogPick?> picks) {
      var calories = 0.0;
      var protein = 0.0;
      for (final pick in picks.whereType<CatalogPick>()) {
        final values = _valuesOf(pick.recipe);
        calories += values.$1 * pick.servings;
        protein += values.$2 * pick.servings;
      }
      return calories < targetCalories * .92 || protein < targetProtein * .85;
    }

    var trial = slots;
    for (var extra = 1; extra <= _maxExtraSnacks; extra++) {
      if (!short(best.$1)) break;
      trial = [...trial, 'Snack'];
      final next = score(trial);
      final points = next.$2 + extra * _extraSnackPoints;
      if (points >= bestPoints) break;
      bestSlots = trial;
      best = next;
      bestPoints = points;
    }
    return CatalogDay(bestSlots, best.$1);
  }

  /// At most this many snacks are added to a planned day.
  static const _maxExtraSnacks = 2;

  /// Points an added snack costs, so fewer meals win when they fit.
  static const _extraSnackPoints = 8.0;

  static (List<CatalogPick?>, double) _scoreDay(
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
    // Fewer candidates per slot for longer days keeps planning quick.
    final perSlot = slots.length <= 4 ? _candidatesPerSlot : 3;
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
      candidates.add(ranked.take(perSlot).toList());
    }

    double deviation(double value, int target) =>
        target <= 0 ? 0 : (value - target).abs() / target * 100;

    // Points that do not depend on portions: repeats and liked foods.
    double fixedPoints(List<Recipe?> day) {
      var points = 0.0;
      final ids = <String>{};
      for (final r in day) {
        if (r == null) continue;
        // A recipe from an earlier day, or twice in one day, only when
        // nothing else is left.
        if (usedIds.contains(r.id)) points += 200;
        if (!ids.add(r.id)) points += 300;
        if (foods.isNotEmpty && _mentionsAny(r, foods)) points -= 3;
      }
      return points;
    }

    // The best portions for a day of recipes, and their points: starting
    // from one and from two servings each, every meal's portion is improved
    // in turn until nothing gets closer (quick even with 0.5 to 3 servings).
    (List<double>, double) bestPortions(List<Recipe?> day) {
      final present = [
        for (var i = 0; i < day.length; i++)
          if (day[i] != null) i,
      ];
      // Macros are parsed from text, so read them once per recipe.
      final values = [for (final i in present) _valuesOf(day[i]!)];
      double points(List<double> servings) {
        var cal = 0.0, p = 0.0, c = 0.0, f = 0.0, cost = 0.0;
        for (var k = 0; k < values.length; k++) {
          final s = servings[k];
          cal += values[k].$1 * s;
          p += values[k].$2 * s;
          c += values[k].$3 * s;
          f += values[k].$4 * s;
          cost += _servingCost(s);
        }
        return cost +
            3 * deviation(cal, targetCalories) +
            // Protein counts double: plans fell far short of it.
            2 * deviation(p, targetProtein) +
            deviation(c, targetCarbs) +
            deviation(f, targetFat);
      }

      (List<double>, double) climb(double start) {
        final servings = List<double>.filled(values.length, start);
        var current = points(servings);
        for (var round = 0; round < 12; round++) {
          var improved = false;
          for (var k = 0; k < servings.length; k++) {
            final kept = servings[k];
            var bestServing = kept;
            var bestPoints = current;
            for (final option in _servingOptions) {
              if (option == kept) continue;
              servings[k] = option;
              final tried = points(servings);
              if (tried < bestPoints - 1e-9) {
                bestPoints = tried;
                bestServing = option;
              }
            }
            servings[k] = bestServing;
            if (bestServing != kept) {
              current = bestPoints;
              improved = true;
            }
          }
          if (!improved) break;
        }
        return (servings, current);
      }

      final fromOne = climb(1);
      final fromTwo = climb(2);
      final win = fromTwo.$2 < fromOne.$2 ? fromTwo : fromOne;
      final portions = List<double>.filled(day.length, 1);
      for (var k = 0; k < present.length; k++) {
        portions[present[k]] = win.$1[k];
      }
      return (portions, win.$2);
    }

    final scored = <(List<CatalogPick?>, double)>[];
    void build(int slot, List<Recipe?> day) {
      if (slot == slots.length) {
        final (portions, points) = bestPortions(day);
        scored.add((
          [
            for (var i = 0; i < day.length; i++)
              day[i] == null ? null : CatalogPick(day[i]!, portions[i]),
          ],
          points + fixedPoints(day),
        ));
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
    return (window[variant.abs() % window.length], best);
  }

  /// Candidates per slot that [pickDay] combines.
  static const _candidatesPerSlot = 5;

  /// Days within this many points of the best one rotate with the variant.
  static const _nearBestPoints = 5.0;

  /// Portions a planned recipe may take (audit improvement, 2026-12-03).
  static const _servingOptions = [1.0, 1.5, 0.5, 2.0, 2.5, 3.0];

  /// Points a portion costs, so one serving wins unless another portion
  /// brings the day clearly closer (3 points are 1 % of the calories).
  static double _servingCost(double servings) => switch (servings) {
    1.0 => 0,
    1.5 || 0.5 => 3,
    2.0 => 6,
    2.5 => 9,
    _ => 12,
  };

  static final _values = Expando<(int, int, int, int)>();

  /// Calories, protein, carbs, and fat of [r], cached per recipe.
  static (int, int, int, int) _valuesOf(Recipe r) =>
      _values[r] ??= (r.calories, r.proteinGrams, r.carbsGrams, r.fatGrams);

  static bool _mentionsAny(Recipe r, Set<String> foods) {
    final text = [
      r.title,
      for (final i in r.ingredients) i.name,
    ].join(' ').toLowerCase();
    return foods.any(text.contains);
  }

  /// A planned meal for [slot] backed by [recipe], at [servings] portions
  /// (calories and macros scaled).
  static PlannedMeal plannedMeal(
    Recipe recipe, {
    required String slot,
    String? time,
    String? id,
    double servings = 1,
  }) => PlannedMeal(
    id: id ?? '${_prefix[slot] ?? 'm4'}_cat_${recipe.id}',
    type: slot,
    time: time ?? timeFor(slot),
    title: recipe.title,
    calories: (recipe.calories * servings).round(),
    protein: servings == 1
        ? recipe.protein.replaceAll(' ', '')
        : '${(recipe.proteinGrams * servings).round()}g',
    carbs: servings == 1
        ? recipe.carbs.replaceAll(' ', '')
        : '${(recipe.carbsGrams * servings).round()}g',
    fat: servings == 1
        ? recipe.fat.replaceAll(' ', '')
        : '${(recipe.fatGrams * servings).round()}g',
    imageUrl: recipe.imageUrl,
    allergens: recipe.allergens.isEmpty
        ? 'No declared allergens'
        : 'Contains: ${recipe.allergens.join(', ')}',
    tileColorHex: _color[slot] ?? 0xFFE1E8D6,
    recipeId: recipe.id,
    servings: servings,
  );
}

/// A recipe chosen for a slot and its portion.
class CatalogPick {
  const CatalogPick(this.recipe, this.servings);

  final Recipe recipe;
  final double servings;
}

/// A planned day: the slots actually planned (extra snacks included) and a
/// pick for each (null where the catalog has none).
class CatalogDay {
  const CatalogDay(this.slots, this.picks);

  final List<String> slots;
  final List<CatalogPick?> picks;
}
