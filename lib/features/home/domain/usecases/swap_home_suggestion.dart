import '../entities/home_dashboard.dart';
import '../repositories/home_repository.dart';

/// Replaces the Home AI meal suggestion with another suitable recipe.
class SwapHomeSuggestion {
  const SwapHomeSuggestion(this._repository);

  final HomeRepository _repository;

  Future<HomeDashboard> call() => _repository.swapSuggestion();
}
