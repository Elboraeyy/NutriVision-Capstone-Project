/// Why a typed food could not be checked by the AI service.
enum FoodEstimateFailure {
  /// The AI service cannot answer now (offline, signed out, error, timeout,
  /// or an answer that failed the checks).
  unavailable,

  /// The free usage limit of the AI service is used up for now.
  quota,
}

class FoodEstimateException implements Exception {
  const FoodEstimateException(this.failure);

  final FoodEstimateFailure failure;

  @override
  String toString() => 'FoodEstimateException: ${failure.name}';
}
