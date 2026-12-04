import '../entities/logged_meal.dart';

/// Decides which meal comes next from what the user ate, not from the clock
/// (owner decision, 2026-12-04): someone who sleeps at odd hours has
/// breakfast whenever they wake up.
///
/// The user's eating day starts after the last gap of at least [sleepGap]
/// without eating (taken as sleep). Its first meal is Breakfast, then Lunch,
/// then Dinner; anything after Dinner is a Snack. With no meals logged at
/// all, the clock is the only hint left.
abstract final class MealSlotResolver {
  /// A gap this long without eating starts a new eating day.
  static const sleepGap = Duration(hours: 6);

  static const mainMeals = ['Breakfast', 'Lunch', 'Dinner'];

  /// The slot for a meal eaten at [at], after the eaten [meals] before it.
  static String nextSlot(Iterable<LoggedMeal> meals, DateTime at) {
    final eaten = [
      for (final meal in meals)
        if (meal.isEaten &&
            meal.loggedAt != null &&
            !meal.loggedAt!.isAfter(at))
          meal,
    ]..sort((a, b) => b.loggedAt!.compareTo(a.loggedAt!));
    if (eaten.isEmpty) return clockSlot(at);

    // The meals of the current eating day, newest first.
    final day = <LoggedMeal>[];
    var later = at;
    for (final meal in eaten) {
      if (later.difference(meal.loggedAt!) >= sleepGap) break;
      day.add(meal);
      later = meal.loggedAt!;
    }
    if (day.isEmpty) return mainMeals.first;

    var last = -1;
    for (final meal in day) {
      final index = mainMeals.indexOf(_canonical(meal.category));
      if (index > last) last = index;
    }
    return last + 1 < mainMeals.length ? mainMeals[last + 1] : 'Snack';
  }

  /// The clock's guess, used only when nothing was ever logged.
  static String clockSlot(DateTime time) {
    final hour = time.hour;
    if (hour >= 5 && hour < 11) return 'Breakfast';
    if (hour >= 11 && hour < 16) return 'Lunch';
    if (hour >= 16 && hour < 22) return 'Dinner';
    return 'Snack';
  }

  static String _canonical(String category) {
    final lower = category.trim().toLowerCase();
    for (final slot in mainMeals) {
      if (slot.toLowerCase() == lower) return slot;
    }
    return 'Snack';
  }
}
