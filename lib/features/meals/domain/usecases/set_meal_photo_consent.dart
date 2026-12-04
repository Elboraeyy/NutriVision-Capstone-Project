import '../repositories/meal_scan_repository.dart';

/// Records the user's answer about sending meal photos to the AI service.
class SetMealPhotoConsent {
  const SetMealPhotoConsent(this._repository);

  final MealScanRepository _repository;

  Future<void> call(bool allowed) => _repository.setPhotoConsent(allowed);
}
