/// Why a meal photo could not be turned into a meal.
enum MealScanFailure {
  /// The photo does not show food.
  notFood,

  /// The AI service cannot answer now (offline, signed out, error, timeout).
  unavailable,

  /// The free usage limit of the AI service is used up for now.
  quota,

  /// The photo could not be read or is too large.
  unreadable,

  /// The camera or the photo library is not allowed.
  permissionDenied,
}

class MealScanException implements Exception {
  const MealScanException(this.failure);

  final MealScanFailure failure;

  @override
  String toString() => 'MealScanException: ${failure.name}';
}
