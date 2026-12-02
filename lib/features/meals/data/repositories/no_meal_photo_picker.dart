import '../../domain/entities/meal_photo.dart';
import '../../domain/repositories/meal_scan_repository.dart';

/// A [MealPhotoPicker] with no camera or library (tests and previews): every
/// pick is cancelled.
class NoMealPhotoPicker implements MealPhotoPicker {
  const NoMealPhotoPicker();

  @override
  Future<MealPhoto?> pick(MealPhotoSource source) async => null;
}
