import '../../domain/entities/nutrition_targets.dart';
import '../../domain/entities/onboarding_profile.dart';

/// The `onboarding` section of `users/{uid}/preferences/current`.
///
/// The same document holds the profile feature's `settings` section; each
/// feature writes only its own section (`mergeFields`), so neither
/// overwrites the other. Values are brought within the limits of
/// `firestore.rules` before writing, because a write rejected while offline
/// would be lost.
abstract final class OnboardingPreferencesSection {
  /// `users/{uid}/<collection>/<documentId>`.
  static const collection = 'preferences';
  static const documentId = 'current';
  static const field = 'onboarding';
  static const schemaVersionField = 'schemaVersion';
  static const updatedAtField = 'updatedAt';
  static const schemaVersion = 1;

  /// Every field of the section. `firestore.rules` allows exactly these.
  static const fields = {
    'goal',
    'age',
    'heightCm',
    'weightKg',
    'gender',
    'activityLevel',
    'dietaryPreferences',
    'favoriteFoods',
    'excludedIngredients',
    'allergies',
    'noAllergies',
    'customTargets',
    'isCompleted',
  };

  static const maxListItems = 50;
  static const maxTextLength = 100;

  /// The fields written for [profile], within the rules' limits:
  /// text is cut to 100 characters, lists keep their first 50 items of up
  /// to 100 characters, out-of-range body metrics are left out (null), and
  /// targets are clamped.
  static Map<String, Object?> toFirestore(OnboardingProfile profile) {
    final targets = profile.customTargets;
    return {
      'goal': _text(profile.goal),
      'age': _intIn(profile.age, 1, 150),
      'heightCm': _numberIn(profile.heightCm, 1, 400),
      'weightKg': _numberIn(profile.weightKg, 1, 1000),
      'gender': _text(profile.gender),
      'activityLevel': _text(profile.activityLevel),
      'dietaryPreferences': _list(profile.dietaryPreferences),
      'favoriteFoods': _list(profile.favoriteFoods),
      'excludedIngredients': _list(profile.excludedIngredients),
      'allergies': _list(profile.allergies),
      'noAllergies': profile.noAllergies,
      'customTargets': targets == null ? null : _targets(targets),
      'isCompleted': profile.isCompleted,
    };
  }

  /// The profile stored in a section read from Firestore, or the default
  /// (empty) profile when there is none.
  static OnboardingProfile fromFirestore(Object? section) {
    final map = _stringKeyed(section);
    return map == null
        ? const OnboardingProfile()
        : OnboardingProfile.fromJson(map);
  }

  static Map<String, Object> _targets(NutritionTargets t) => {
    'calories': t.calories.clamp(0, 20000),
    'proteinGrams': t.proteinGrams.clamp(0, 5000),
    'carbsGrams': t.carbsGrams.clamp(0, 5000),
    'fatGrams': t.fatGrams.clamp(0, 5000),
    'waterMl': t.waterMl.clamp(0, 20000),
    'isPersonalizedFromMetrics': t.isPersonalizedFromMetrics,
    'isCustomOverride': t.isCustomOverride,
  };

  static String? _text(String? value) {
    if (value == null) return null;
    return value.length <= maxTextLength
        ? value
        : value.substring(0, maxTextLength);
  }

  static List<String> _list(Set<String> values) => values
      .where((v) => v.length <= maxTextLength)
      .take(maxListItems)
      .toList(growable: false);

  static int? _intIn(int? value, int low, int high) =>
      value != null && value >= low && value <= high ? value : null;

  static double? _numberIn(double? value, double low, double high) =>
      value != null && value.isFinite && value >= low && value <= high
      ? value
      : null;

  /// Firestore maps may arrive as `Map<Object?, Object?>`; the entities
  /// expect `Map<String, dynamic>` (also for nested maps).
  static Map<String, dynamic>? _stringKeyed(Object? value) {
    if (value is! Map) return null;
    return {
      for (final entry in value.entries)
        entry.key.toString(): entry.value is Map
            ? _stringKeyed(entry.value)
            : entry.value,
    };
  }
}
