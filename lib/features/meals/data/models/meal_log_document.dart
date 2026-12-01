import '../../domain/entities/logged_meal.dart';

/// A logged meal in Firestore: `users/{uid}/mealLogs/{mealId}`.
///
/// The meal keeps its own nutrition snapshot, so history stays the same when
/// the recipe catalog changes; `recipeId` only links back to Supabase.
/// Values are brought within `firestore.rules` before writing, because a
/// write rejected while offline would be lost.
abstract final class MealLogDocument {
  /// The subcollection under `users/{uid}`.
  static const collection = 'mealLogs';

  static const loggedAtField = 'loggedAt';
  static const createdAtField = 'createdAt';
  static const updatedAtField = 'updatedAt';

  /// Every field the app writes. `firestore.rules` allows exactly these.
  static const fields = {
    'id',
    'name',
    'category',
    'timeLabel',
    'servingLabel',
    'imageUrl',
    'nutrition',
    'foods',
    'isEaten',
    loggedAtField,
    'recipeId',
    'plannedMealId',
    createdAtField,
    updatedAtField,
  };

  static const maxFoods = 50;

  // Same pattern as isDocId() in firestore.rules.
  static final _idPattern = RegExp(r'^[A-Za-z0-9._~-]{1,128}$');

  /// Whether [mealId] can be used as the document id.
  static bool isValidId(String mealId) => _idPattern.hasMatch(mealId);

  /// The fields written for [meal]. A new meal includes `createdAt`; an edit
  /// leaves it out so the stored value is kept (the rules reject a change).
  /// [serverTimestamp] is the data source's server timestamp sentinel.
  /// `loggedAt` is a [DateTime], which Firestore stores as a timestamp.
  static Map<String, Object?> toFirestore(
    LoggedMeal meal, {
    required Object serverTimestamp,
    required bool isNew,
  }) {
    final nutrition = meal.nutrition;
    return {
      'id': meal.id,
      'name': _cut(meal.name, 200),
      'category': _cut(meal.category, 200),
      'timeLabel': _cut(meal.timeLabel, 200),
      'servingLabel': _cut(meal.servingLabel, 200),
      'imageUrl': meal.imageUrl.length <= 2048 ? meal.imageUrl : '',
      'nutrition': {
        'calories': nutrition.calories.clamp(0, 20000),
        'protein': _cut(nutrition.protein, 50),
        'carbs': _cut(nutrition.carbs, 50),
        'fat': _cut(nutrition.fat, 50),
      },
      'foods': meal.foods
          .take(maxFoods)
          .map((food) => food.toJson())
          .toList(growable: false),
      'isEaten': meal.isEaten,
      loggedAtField: meal.effectiveLoggedAt,
      'recipeId': _idOrNull(meal.recipeId),
      'plannedMealId': _idOrNull(meal.plannedMealId),
      if (isNew) createdAtField: serverTimestamp,
      updatedAtField: serverTimestamp,
    };
  }

  /// The meal stored in [data]. `loggedAt` must already be a [DateTime]
  /// (the data source converts Firestore timestamps); nested maps may be
  /// untyped.
  static LoggedMeal fromFirestore(String id, Map<Object?, Object?> data) {
    final json = _stringKeyed(data);
    final loggedAt = json[loggedAtField];
    return LoggedMeal.fromJson({
      ...json,
      'id': id,
      loggedAtField: loggedAt is DateTime ? loggedAt.toIso8601String() : null,
    });
  }

  static String _cut(String value, int max) =>
      value.length <= max ? value : value.substring(0, max);

  static String? _idOrNull(String? value) =>
      value != null && value.length <= 128 ? value : null;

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
