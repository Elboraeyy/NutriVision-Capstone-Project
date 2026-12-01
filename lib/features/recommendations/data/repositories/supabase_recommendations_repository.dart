import 'dart:async';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/repositories/recommendations_repository.dart';
import '../datasources/meal_catalog_remote_data_source.dart';
import '../datasources/saved_recipes_remote_data_source.dart';
import '../mappers/meal_recipe_mapper.dart';
import 'in_memory_recommendations_repository.dart';

/// Production [RecommendationsRepository] backed by the Supabase meal catalog.
///
/// The remote catalog is the only recipe source: it is fetched once, mapped
/// to [Recipe] entities, and cached for the session. Personalization, search,
/// and the per-user saved list reuse the local logic of
/// [InMemoryRecommendationsRepository], seeded with the catalog recipes only
/// (its sample recipes are never used here).
///
/// A failed fetch throws [MealCatalogException] and is retried on the next
/// call.
class SupabaseRecommendationsRepository implements RecommendationsRepository {
  SupabaseRecommendationsRepository({
    required MealCatalogRemoteDataSource remoteDataSource,
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
    OnboardingRepository? onboardingRepository,
    SavedRecipesRemoteDataSource? savedRecipesRemote,
  }) : _remoteDataSource = remoteDataSource,
       _store = store,
       _authRepository = authRepository,
       _onboardingRepository = onboardingRepository,
       _savedRecipesRemote = savedRecipesRemote;

  final MealCatalogRemoteDataSource _remoteDataSource;
  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  final OnboardingRepository? _onboardingRepository;

  /// Per-account saved recipes in Firestore; see
  /// [InMemoryRecommendationsRepository].
  final SavedRecipesRemoteDataSource? _savedRecipesRemote;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  InMemoryRecommendationsRepository? _catalog;
  Future<InMemoryRecommendationsRepository>? _loading;
  StreamSubscription<void>? _catalogChangesSub;

  @override
  Stream<void> get changes => _changesController.stream;

  /// Loads the catalog once; concurrent callers share the same request.
  Future<InMemoryRecommendationsRepository> _ensureCatalog() {
    final ready = _catalog;
    if (ready != null) return Future.value(ready);
    return _loading ??= _loadCatalog().whenComplete(() => _loading = null);
  }

  Future<InMemoryRecommendationsRepository> _loadCatalog() async {
    final meals = await _remoteDataSource.fetchMeals();
    final seen = <String>{};
    final recipes = [
      for (final meal in meals)
        // Guard against duplicate rows; the database id is the identity.
        if (seen.add(meal.id)) MealRecipeMapper.toRecipe(meal),
    ];
    final catalog = InMemoryRecommendationsRepository(
      initialRecipes: recipes,
      store: _store,
      authRepository: _authRepository,
      onboardingRepository: _onboardingRepository,
      savedRecipesRemote: _savedRecipesRemote,
    );
    await catalog.initialize();
    _catalogChangesSub = catalog.changes.listen((_) {
      if (!_changesController.isClosed) _changesController.add(null);
    });
    _catalog = catalog;
    return catalog;
  }

  @override
  Future<void> initialize() async {
    await _ensureCatalog();
  }

  @override
  Future<List<Recipe>> getRecommendedRecipes() async =>
      (await _ensureCatalog()).getRecommendedRecipes();

  @override
  Future<Recipe?> getRecipeById(String id) async =>
      (await _ensureCatalog()).getRecipeById(id);

  @override
  Future<List<Recipe>> searchRecipes({
    String? query,
    List<String>? ingredients,
    int? maxCalories,
    int? minProtein,
  }) async => (await _ensureCatalog()).searchRecipes(
    query: query,
    ingredients: ingredients,
    maxCalories: maxCalories,
    minProtein: minProtein,
  );

  @override
  Future<void> toggleSaveRecipe(String id) async =>
      (await _ensureCatalog()).toggleSaveRecipe(id);

  @override
  Future<List<Recipe>> getSavedRecipes() async =>
      (await _ensureCatalog()).getSavedRecipes();

  void dispose() {
    _catalogChangesSub?.cancel();
    _catalog?.dispose();
    _changesController.close();
  }
}
