import '../entities/home_dashboard.dart';

abstract interface class HomeRepository {
  Stream<void> get changes;
  Future<HomeDashboard> getDashboard();

  /// Moves the AI meal suggestion to the next suitable recipe (safe for the
  /// user's allergies and diet) and returns the refreshed dashboard. The
  /// suggestion stays the same when there is no other suitable recipe.
  Future<HomeDashboard> swapSuggestion();
}
