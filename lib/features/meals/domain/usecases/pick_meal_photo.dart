import '../entities/meal_photo.dart';
import '../repositories/meal_scan_repository.dart';

/// Takes a meal photo with the camera or chooses one from the library.
class PickMealPhoto {
  const PickMealPhoto(this._picker);

  final MealPhotoPicker _picker;

  Future<MealPhoto?> call(MealPhotoSource source) => _picker.pick(source);
}
