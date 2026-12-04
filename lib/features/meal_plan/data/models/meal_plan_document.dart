import '../../domain/entities/daily_meal_plan.dart';

/// One day's plan in Firestore: `users/{uid}/mealPlans/{yyyy-MM-dd}`.
///
/// `formattedDate` and `isToday` are not stored: they depend on the day the
/// plan is read and are derived then. Values are brought within
/// `firestore.rules` before writing, because a write rejected while offline
/// would be lost.
abstract final class MealPlanDocument {
  /// The subcollection under `users/{uid}`.
  static const collection = 'mealPlans';

  static const dateField = 'date';
  static const updatedAtField = 'updatedAt';

  /// Every field the app writes. `firestore.rules` allows exactly these.
  static const fields = {
    dateField,
    'meals',
    'nutrition',
    'statusNote',
    updatedAtField,
  };

  static const maxMeals = 12;
  static const maxTextLength = 500;

  // Same pattern as isDateId() in firestore.rules.
  static final _datePattern = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$');

  /// The document id of [date]: its local day as `yyyy-MM-dd`.
  static String idFor(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  static bool isValidId(String id) => _datePattern.hasMatch(id);

  /// The fields written for [plan]. [serverTimestamp] is the data source's
  /// server timestamp sentinel.
  static Map<String, Object?> toFirestore(
    DailyMealPlan plan, {
    required Object serverTimestamp,
  }) {
    final nutrition = plan.nutrition.toJson();
    int macro(String key, int max) =>
        ((nutrition[key] as num?)?.toInt() ?? 0).clamp(0, max);
    final note = nutrition['note'] as String?;
    return {
      dateField: idFor(plan.date),
      'meals': plan.meals
          .take(maxMeals)
          .map((meal) => meal.toJson())
          .toList(growable: false),
      'nutrition': {
        'calories': macro('calories', 50000),
        'targetCalories': macro('targetCalories', 50000),
        'proteinGrams': macro('proteinGrams', 5000),
        'targetProteinGrams': macro('targetProteinGrams', 5000),
        'carbsGrams': macro('carbsGrams', 5000),
        'targetCarbsGrams': macro('targetCarbsGrams', 5000),
        'fatGrams': macro('fatGrams', 5000),
        'targetFatGrams': macro('targetFatGrams', 5000),
        'note': note == null ? null : _cut(note),
      },
      'statusNote': _cut(plan.statusNote),
      updatedAtField: serverTimestamp,
    };
  }

  /// The plan stored under [id]; nested maps and lists may be untyped.
  static DailyMealPlan fromFirestore(String id, Map<Object?, Object?> data) {
    final parts = id.split('-').map(int.parse).toList();
    final day = DateTime(parts[0], parts[1], parts[2]);
    return DailyMealPlan.fromJson({
      ..._stringKeyed(data),
      dateField: day.toIso8601String(),
    });
  }

  static String _cut(String value) =>
      value.length <= maxTextLength ? value : value.substring(0, maxTextLength);

  static Map<String, dynamic> _stringKeyed(Map<Object?, Object?> map) => {
    for (final entry in map.entries)
      entry.key.toString(): _normalize(entry.value),
  };

  static Object? _normalize(Object? value) => switch (value) {
    Map<Object?, Object?>() => _stringKeyed(value),
    List<Object?>() => value.map(_normalize).toList(growable: false),
    _ => value,
  };
}
