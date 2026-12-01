import '../entities/nutrition_targets.dart';
import '../entities/onboarding_profile.dart';

abstract interface class OnboardingRepository {
  OnboardingProfile get draft;

  /// Effective daily calorie, macro, and hydration targets for the user.
  NutritionTargets get effectiveTargets;

  /// Emits whenever the profile, preferences, allergies, or targets change.
  Stream<OnboardingProfile> get profileChanges;

  /// Whether [draft] is the signed-in account's known profile.
  ///
  /// False only when the profile could not be loaded, for example on a new
  /// device that is offline before the account's profile was ever synced.
  /// [draft] is then empty and must not be read as "onboarding not done".
  bool get isProfileAvailable;

  Future<void> initialize();

  Future<void> saveDraft(OnboardingProfile profile);

  Future<void> complete(OnboardingProfile profile);

  Future<void> reset();
}
