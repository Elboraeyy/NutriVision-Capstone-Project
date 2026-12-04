import '../entities/nutrition_targets.dart';
import '../entities/onboarding_profile.dart';

/// Pure deterministic calculator for daily calorie, macro, and hydration
/// targets.
///
/// Reviewed with the owner on 2026-12-04 (targets felt far too high):
/// - Maintenance: Mifflin-St Jeor BMR × activity; an unknown activity counts
///   as lightly active.
/// - Goal: a share of the user's own needs (lose −18%, at most 550 kcal; gain
///   +12%, at most 450; build muscle +7%, at most 300), never below 1,500 kcal
///   for men, 1,200 for women, 1,350 otherwise.
/// - Protein follows body weight (1.2 to 2.2 g/kg, from a healthy reference
///   weight when the BMI is above 27), fat at least 0.8 g/kg, carbs the rest.
///
/// Without age, height, and weight a 2,100 kcal adult baseline is used.
abstract final class NutritionTargetCalculator {
  static const double _baselineCalories = 2100;

  static NutritionTargets calculate(OnboardingProfile profile) {
    if (profile.customTargets != null) {
      return profile.customTargets!.copyWith(isCustomOverride: true);
    }

    final goal = _goal(profile);
    final metrics = _metrics(profile);
    final maintenance = metrics == null
        ? _baselineCalories
        : metrics.bmr * _activity(profile);
    final change = _goalChange(goal, maintenance);
    final rawCalories = (maintenance + change).clamp(_floor(profile), 4000.0);
    final calories = (rawCalories / 10.0).round() * 10;

    final weight = profile.weightKg;
    final hasWeight = weight != null && weight > 0;
    final int proteinGrams;
    final int fatGrams;
    if (hasWeight) {
      final reference = _referenceWeight(profile);
      var protein = (reference * _proteinPerKg(goal, profile)).round();
      // Never more than 2.2 g/kg of actual weight, nor 35% of calories.
      protein = protein.clamp(
        (weight * 1.2).round(),
        [
          (weight * 2.2).round(),
          (calories * .35 / 4).round(),
        ].reduce((a, b) => a < b ? a : b),
      );
      proteinGrams = protein;
      final fatShare = goal == 'build muscle' ? .25 : .28;
      final fatFloor = (weight * .8).round();
      final fat = (calories * fatShare / 9).round();
      fatGrams = fat < fatFloor ? fatFloor : fat;
    } else {
      proteinGrams = (calories * .22 / 4).round();
      fatGrams = (calories * .28 / 9).round();
    }
    final carbsGrams = ((calories - proteinGrams * 4 - fatGrams * 9) / 4)
        .round()
        .clamp(50, 600);

    final activityHydrationBonus = switch (profile.activityLevel
        ?.trim()
        .toLowerCase()) {
      'moderate' || 'moderately active' => 200.0,
      'active' || 'very active' => 400.0,
      _ => 0.0,
    };
    final int waterMl;
    if (hasWeight) {
      // About 30 ml/kg to drink; food covers the rest of the water need.
      final rawWater = ((weight * 30.0) + activityHydrationBonus).clamp(
        1600.0,
        3500.0,
      );
      waterMl = (rawWater / 50.0).round() * 50;
    } else {
      waterMl = switch (goal) {
        'build muscle' => 2500,
        'lose weight' => 2300,
        'gain weight' => 2200,
        _ => 2000,
      };
    }

    return NutritionTargets(
      calories: calories,
      proteinGrams: proteinGrams,
      carbsGrams: carbsGrams,
      fatGrams: fatGrams,
      waterMl: waterMl,
      isPersonalizedFromMetrics: metrics != null,
      isCustomOverride: false,
    );
  }

  /// One line on how the calorie target was worked out, for example
  /// "Your needs ≈ 2,608 kcal a day (Mifflin-St Jeor × moderately active),
  /// +7% to build muscle." Null for custom targets or without body metrics.
  static String? explain(OnboardingProfile profile) {
    if (profile.customTargets != null) return null;
    final metrics = _metrics(profile);
    if (metrics == null) return null;
    final goal = _goal(profile);
    final maintenance = metrics.bmr * _activity(profile);
    final change = _goalChange(goal, maintenance);
    final percent = (change / maintenance * 100).round();
    final activity = (profile.activityLevel?.trim().isNotEmpty ?? false)
        ? profile.activityLevel!.trim().toLowerCase()
        : 'lightly active';
    final goalPart = switch (goal) {
      'lose weight' => ', $percent% to lose weight',
      'gain weight' => ', +$percent% to gain weight',
      'build muscle' => ', +$percent% to build muscle',
      _ => ', kept as they are',
    };
    return 'Your needs ≈ ${_thousands(maintenance.round())} kcal a day '
        '(Mifflin-St Jeor × $activity)$goalPart.';
  }

  static String _goal(OnboardingProfile profile) =>
      (profile.goal ?? 'Eat healthier').trim().toLowerCase();

  static ({double bmr})? _metrics(OnboardingProfile profile) {
    final age = profile.age;
    final height = profile.heightCm;
    final weight = profile.weightKg;
    if (age == null || age <= 0 || height == null || height <= 0) return null;
    if (weight == null || weight <= 0) return null;
    final offset = switch (profile.gender?.toLowerCase()) {
      'male' => 5.0,
      'female' => -161.0,
      _ => -78.0,
    };
    return (bmr: 10.0 * weight + 6.25 * height - 5.0 * age + offset);
  }

  static double _activity(OnboardingProfile profile) =>
      switch (profile.activityLevel?.trim().toLowerCase()) {
        'sedentary' => 1.2,
        'light' || 'lightly active' => 1.375,
        'moderate' || 'moderately active' => 1.5,
        'active' => 1.6,
        'very active' => 1.725,
        // Most people are not very active; the lower guess is safer.
        _ => 1.375,
      };

  static double _goalChange(String goal, double maintenance) => switch (goal) {
    'lose weight' => -(maintenance * .18).clamp(250.0, 550.0),
    'gain weight' => (maintenance * .12).clamp(200.0, 450.0),
    'build muscle' => (maintenance * .07).clamp(120.0, 300.0),
    _ => 0.0,
  };

  static double _floor(OnboardingProfile profile) =>
      switch (profile.gender?.toLowerCase()) {
        'male' => 1500.0,
        'female' => 1200.0,
        _ => 1350.0,
      };

  static double _proteinPerKg(String goal, OnboardingProfile profile) {
    final base = switch (goal) {
      'build muscle' || 'lose weight' => 1.8,
      'gain weight' => 1.6,
      _ => 1.2,
    };
    final vegan = profile.dietaryPreferences.contains('Vegan');
    // Plant protein is less digestible: a little more, still within range.
    return vegan ? base + .1 : base;
  }

  /// Weight for protein: a healthy reference weight (BMI 25) when the BMI is
  /// above 27, so protein does not grow with body fat.
  static double _referenceWeight(OnboardingProfile profile) {
    final weight = profile.weightKg!;
    final height = profile.heightCm;
    if (height == null || height <= 0) return weight;
    final metres = height / 100;
    final bmi = weight / (metres * metres);
    return bmi > 27 ? 25 * metres * metres : weight;
  }

  static String _thousands(int value) {
    final text = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) buffer.write(',');
      buffer.write(text[i]);
    }
    return buffer.toString();
  }
}
