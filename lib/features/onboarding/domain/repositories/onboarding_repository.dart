import '../entities/nutrition_targets.dart';
import '../entities/onboarding_profile.dart';

abstract interface class OnboardingRepository {
  OnboardingProfile get draft;

  /// Effective daily calorie, macro, and hydration targets for the user.
  NutritionTargets get effectiveTargets;

  /// Emits whenever the profile, preferences, allergies, or targets change.
  Stream<OnboardingProfile> get profileChanges;

  Future<void> initialize();

  Future<void> saveDraft(OnboardingProfile profile);

  Future<void> complete(OnboardingProfile profile);

  Future<void> reset();
}
