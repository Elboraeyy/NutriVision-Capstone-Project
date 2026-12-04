import '../services/nutrition_target_calculator.dart';
import 'nutrition_targets.dart';

class OnboardingProfile {
  const OnboardingProfile({
    this.goal,
    this.age,
    this.heightCm,
    this.weightKg,
    this.gender,
    this.activityLevel,
    this.dietaryPreferences = const {},
    this.favoriteFoods = const {},
    this.excludedIngredients = const {},
    this.allergies = const {},
    this.noAllergies = false,
    this.customTargets,
    this.isCompleted = false,
  });

  final String? goal;
  final int? age;
  final double? heightCm;
  final double? weightKg;
  final String? gender;
  final String? activityLevel;
  final Set<String> dietaryPreferences;
  final Set<String> favoriteFoods;
  final Set<String> excludedIngredients;
  final Set<String> allergies;
  final bool noAllergies;
  final NutritionTargets? customTargets;
  final bool isCompleted;

  /// Effective active allergen exclusions (empty when [noAllergies] is true).
  Set<String> get activeAllergies => noAllergies ? const {} : allergies;

  /// Dynamically calculated (or user-customized) daily nutrition targets.
  NutritionTargets get effectiveTargets =>
      NutritionTargetCalculator.calculate(this);

  OnboardingProfile copyWith({
    String? goal,
    int? age,
    double? heightCm,
    double? weightKg,
    String? gender,
    String? activityLevel,
    Set<String>? dietaryPreferences,
    Set<String>? favoriteFoods,
    Set<String>? excludedIngredients,
    Set<String>? allergies,
    bool? noAllergies,
    NutritionTargets? customTargets,
    bool clearCustomTargets = false,
    bool? isCompleted,
  }) {
    return OnboardingProfile(
      goal: goal ?? this.goal,
      age: age ?? this.age,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      gender: gender ?? this.gender,
      activityLevel: activityLevel ?? this.activityLevel,
      dietaryPreferences: dietaryPreferences ?? this.dietaryPreferences,
      favoriteFoods: favoriteFoods ?? this.favoriteFoods,
      excludedIngredients: excludedIngredients ?? this.excludedIngredients,
      allergies: allergies ?? this.allergies,
      noAllergies: noAllergies ?? this.noAllergies,
      customTargets: clearCustomTargets
          ? null
          : (customTargets ?? this.customTargets),
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
    'goal': goal,
    'age': age,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'gender': gender,
    'activityLevel': activityLevel,
    'dietaryPreferences': dietaryPreferences.toList(growable: false),
    'favoriteFoods': favoriteFoods.toList(growable: false),
    'excludedIngredients': excludedIngredients.toList(growable: false),
    'allergies': allergies.toList(growable: false),
    'noAllergies': noAllergies,
    'customTargets': customTargets?.toJson(),
    'isCompleted': isCompleted,
  };

  factory OnboardingProfile.fromJson(Map<String, dynamic> json) {
    final customMap = json['customTargets'];
    return OnboardingProfile(
      goal: json['goal'] as String?,
      age: (json['age'] as num?)?.toInt(),
      heightCm: (json['heightCm'] as num?)?.toDouble(),
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      gender: json['gender'] as String?,
      activityLevel: json['activityLevel'] as String?,
      dietaryPreferences:
          (json['dietaryPreferences'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toSet() ??
          const {},
      favoriteFoods:
          (json['favoriteFoods'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toSet() ??
          const {},
      excludedIngredients:
          (json['excludedIngredients'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toSet() ??
          const {},
      allergies:
          (json['allergies'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toSet() ??
          const {},
      noAllergies: json['noAllergies'] as bool? ?? false,
      customTargets: customMap is Map<String, dynamic>
          ? NutritionTargets.fromJson(customMap)
          : null,
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}
