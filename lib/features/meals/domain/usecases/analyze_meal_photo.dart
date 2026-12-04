import '../entities/meal_photo.dart';
import '../entities/scanned_meal.dart';
import '../repositories/meal_scan_repository.dart';

/// Estimates the meal in a photo with the AI service.
class AnalyzeMealPhoto {
  const AnalyzeMealPhoto(this._repository);

  final MealScanRepository _repository;

  Future<ScannedMeal> call(MealPhoto photo) => _repository.analyze(photo);
}
