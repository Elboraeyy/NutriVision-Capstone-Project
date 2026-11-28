import '../entities/nutrition_targets.dart';
import '../entities/onboarding_profile.dart';

/// Pure deterministic calculator for daily calorie, macro, and hydration targets.
///
/// Uses Mifflin-St Jeor BMR + activity multiplier when optional body metrics
/// (age, height, weight) are available, and gracefully falls back to goal- and
/// diet-adjusted reference baselines when optional metrics are omitted.
abstract final class NutritionTargetCalculator {
  static NutritionTargets calculate(OnboardingProfile profile) {
    if (profile.customTargets != null) {
      return profile.customTargets!.copyWith(isCustomOverride: true);
    }

    final hasBodyMetrics =
        profile.age != null &&
        profile.age! > 0 &&
        profile.heightCm != null &&
        profile.heightCm! > 0 &&
        profile.weightKg != null &&
        profile.weightKg! > 0;

    final double maintenanceCalories;
    if (hasBodyMetrics) {
      final bmrBase =
          (10.0 * profile.weightKg!) +
          (6.25 * profile.heightCm!) -
          (5.0 * profile.age!);
      final genderOffset = switch (profile.gender?.toLowerCase()) {
        'male' => 5.0,
        'female' => -161.0,
        _ => -78.0,
      };
      final normalizedActivity = profile.activityLevel?.trim().toLowerCase();
      final activityMultiplier = switch (normalizedActivity) {
        'sedentary' => 1.2,
        'light' || 'lightly active' => 1.375,
        'moderate' || 'moderately active' => 1.5,
        'active' => 1.65,
        'very active' => 1.8,
        _ => 1.45,
      };
      maintenanceCalories = (bmrBase + genderOffset) * activityMultiplier;
    } else {
      // Evidence-based adult baseline when optional profile fields haven't
      // been entered yet.
      maintenanceCalories = 2100.0;
    }

    final normalizedGoal = (profile.goal ?? 'Eat healthier')
        .trim()
        .toLowerCase();
    final calorieAdjustment = switch (normalizedGoal) {
      'lose weight' => -400.0,
      'maintain weight' => 0.0,
      'gain weight' => 350.0,
      'build muscle' => 250.0,
      'eat healthier' => 0.0,
      _ => -100.0,
    };

    final rawCalories = (maintenanceCalories + calorieAdjustment).clamp(
      1300.0,
      4200.0,
    );
    final calories = (rawCalories / 10.0).round() * 10;

    final isVegan = profile.dietaryPreferences.contains('Vegan');
    var (proteinRatio, carbsRatio, fatRatio) = switch (normalizedGoal) {
      'lose weight' => (0.30, 0.40, 0.30),
      'build muscle' => (0.32, 0.43, 0.25),
      'gain weight' => (0.24, 0.49, 0.27),
      'maintain weight' => (0.25, 0.45, 0.30),
      _ => (0.25, 0.45, 0.30),
    };

    if (isVegan) {
      proteinRatio = (proteinRatio - 0.03).clamp(0.20, 0.30);
      carbsRatio = (carbsRatio + 0.04).clamp(0.40, 0.55);
      fatRatio = 1.0 - proteinRatio - carbsRatio;
    }

    var proteinGrams = ((calories * proteinRatio) / 4.0).round();
    if (profile.weightKg != null && profile.weightKg! > 0) {
      final minProteinPerKg = normalizedGoal == 'build muscle'
          ? 1.8
          : normalizedGoal == 'lose weight'
          ? 1.6
          : 1.2;
      final floorProtein = (profile.weightKg! * minProteinPerKg).round();
      if (proteinGrams < floorProtein) {
        proteinGrams = floorProtein.clamp(60, (calories * 0.40 / 4).round());
      }
    }

    final fatGrams = ((calories * fatRatio) / 9.0).round();
    final remainingForCarbs = calories - (proteinGrams * 4) - (fatGrams * 9);
    final carbsGrams = (remainingForCarbs / 4.0).round().clamp(50, 600);

    final activityHydrationBonus = switch (profile.activityLevel
        ?.trim()
        .toLowerCase()) {
      'moderate' || 'moderately active' => 200.0,
      'active' || 'very active' => 400.0,
      _ => 0.0,
    };

    final int waterMl;
    if (profile.weightKg != null && profile.weightKg! > 0) {
      final rawWater = ((profile.weightKg! * 35.0) + activityHydrationBonus)
          .clamp(1750.0, 4000.0);
      waterMl = (rawWater / 50.0).round() * 50;
    } else {
      waterMl = switch (normalizedGoal) {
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
      isPersonalizedFromMetrics: hasBodyMetrics,
      isCustomOverride: false,
    );
  }
}
