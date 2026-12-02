import '../repositories/meal_scan_repository.dart';

/// Whether the user allowed sending meal photos to the AI service (null:
/// not asked yet).
class GetMealPhotoConsent {
  const GetMealPhotoConsent(this._repository);

  final MealScanRepository _repository;

  Future<bool?> call() => _repository.photoConsent();
}
