import '../../../recommendations/domain/entities/recipe.dart';
import '../../domain/entities/planned_meal.dart';

/// Picks real catalog recipes for the slots of a draft day so the day
/// approaches the user's calorie and protein targets without repeating a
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
      if (foods.isNotEmpty) {
        final text = [
          r.title,
          for (final i in r.ingredients) i.name,
        ].join(' ').toLowerCase();
        if (foods.any(text.contains)) points += 15;
      }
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
