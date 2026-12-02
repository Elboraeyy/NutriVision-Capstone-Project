import '../entities/meal_photo.dart';
import '../entities/scanned_meal.dart';

/// Turns a meal photo into an estimated meal with the AI service.
abstract interface class MealScanRepository {
  /// Whether the user allowed sending meal photos to the AI service: null
  /// until they answered, then true or false.
  Future<bool?> photoConsent();

  Future<void> setPhotoConsent(bool allowed);

  /// Throws `MealScanException` when no meal can be given.
  Future<ScannedMeal> analyze(MealPhoto photo);
}

/// The camera and the photo library of the device.
abstract interface class MealPhotoPicker {
  /// The chosen photo, or null when the user cancelled. Throws
  /// `MealScanException` (`permissionDenied`, `unreadable`).
  Future<MealPhoto?> pick(MealPhotoSource source);
}
