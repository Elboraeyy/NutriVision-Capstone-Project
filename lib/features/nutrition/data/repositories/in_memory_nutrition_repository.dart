import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../domain/entities/food_nutrition_item.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../datasources/favorite_foods_remote_data_source.dart';

/// Reference food nutrition catalog used to compute real meal calories and
/// macros from portion weights and units.
///
/// Favorite foods come from [favoriteFoodsRemote] (Firestore, per account and
/// synced across devices) when it is given; otherwise they are stored in
/// [store] on this device. Without a signed-in account, favorites with a
/// remote source stay in memory only.
class InMemoryNutritionRepository implements NutritionRepository {
  InMemoryNutritionRepository({
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
    FavoriteFoodsRemoteDataSource? favoriteFoodsRemote,
    this.firstSnapshotTimeout = const Duration(seconds: 10),
  }) : _store = store,
       _authRepository = authRepository,
       _favoritesRemote = favoriteFoodsRemote;

  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  final FavoriteFoodsRemoteDataSource? _favoritesRemote;
  final Map<String, Set<String>> _memoryFavoritesByScope = {};

  /// Longest wait for the first remote favorites of an account; after it the
  /// set starts empty and fills in when Firestore answers.
  final Duration firstSnapshotTimeout;

  static const _guestScope = 'guest';

  /// The account whose favorites [_favoritesSub] follows.
  String? _favoritesScope;
  StreamSubscription<Set<String>>? _favoritesSub;
  Future<void>? _favoritesReady;
  Set<String> _remoteFavorites = {};

  String get _currentScope => _authRepository?.currentScopeId ?? _guestScope;

  String get _favoritesKey =>
      'favorite_foods_v1_${_authRepository?.currentScopeId ?? 'guest'}';
  static const List<FoodNutritionItem> catalog = [
    FoodNutritionItem(
      id: 'grilled-chicken',
      name: 'Grilled chicken',
      category: 'Protein',
      caloriesPer100g: 165,
      proteinPer100g: 31,
      carbsPer100g: 0,
      fatPer100g: 3.6,
      defaultAmount: 120,
      gramsPerServing: 120,
      dietaryTags: {'high-protein', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'salmon-fillet',
      name: 'Salmon fillet',
      category: 'Seafood',
      caloriesPer100g: 208,
      proteinPer100g: 20,
      carbsPer100g: 0,
      fatPer100g: 13,
      defaultAmount: 120,
      gramsPerServing: 120,
      allergens: {'Fish'},
      dietaryTags: {'pescatarian', 'high-protein', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'tuna-canned',
      name: 'Tuna in water',
      category: 'Seafood',
      caloriesPer100g: 116,
      proteinPer100g: 26,
      carbsPer100g: 0,
      fatPer100g: 1,
      defaultAmount: 120,
      gramsPerServing: 120,
      allergens: {'Fish'},
      dietaryTags: {'pescatarian', 'high-protein', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'turkey-breast',
      name: 'Grilled turkey breast',
      category: 'Protein',
      caloriesPer100g: 135,
      proteinPer100g: 30,
      carbsPer100g: 0,
      fatPer100g: 1.5,
      defaultAmount: 120,
      gramsPerServing: 120,
      dietaryTags: {'high-protein', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'eggs',
      name: 'Boiled or poached eggs',
      category: 'Protein',
      caloriesPer100g: 143,
      proteinPer100g: 13,
      carbsPer100g: 1.1,
      fatPer100g: 10,
      defaultAmount: 100,
      gramsPerPiece: 50,
      gramsPerServing: 100,
      allergens: {'Eggs'},
      dietaryTags: {'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'greek-yogurt',
      name: 'Greek yogurt (plain)',
      category: 'Dairy',
      caloriesPer100g: 59,
      proteinPer100g: 10,
      carbsPer100g: 3.6,
      fatPer100g: 0.4,
      defaultAmount: 150,
      gramsPerServing: 150,
      allergens: {'Milk'},
      dietaryTags: {'vegetarian', 'pescatarian', 'high-protein'},
    ),
    FoodNutritionItem(
      id: 'tofu',
      name: 'Firm tofu',
      category: 'Plant Protein',
      caloriesPer100g: 144,
      proteinPer100g: 15.8,
      carbsPer100g: 3.9,
      fatPer100g: 8.7,
      defaultAmount: 120,
      gramsPerServing: 120,
      allergens: {'Soy'},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'lentils',
      name: 'Cooked lentils',
      category: 'Plant Protein',
      caloriesPer100g: 116,
      proteinPer100g: 9,
      carbsPer100g: 20,
      fatPer100g: 0.4,
      defaultAmount: 150,
      gramsPerServing: 150,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'chickpeas',
      name: 'Roasted chickpeas',
      category: 'Plant Protein',
      caloriesPer100g: 164,
      proteinPer100g: 8.9,
      carbsPer100g: 27.4,
      fatPer100g: 2.6,
      defaultAmount: 120,
      gramsPerServing: 120,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'cooked-quinoa',
      name: 'Cooked quinoa',
      category: 'Grains',
      caloriesPer100g: 120,
      proteinPer100g: 4.4,
      carbsPer100g: 21.3,
      fatPer100g: 1.9,
      defaultAmount: 150,
      gramsPerServing: 150,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'cooked-rice',
      name: 'Cooked brown rice',
      category: 'Grains',
      caloriesPer100g: 112,
      proteinPer100g: 2.6,
      carbsPer100g: 23.5,
      fatPer100g: 0.9,
      defaultAmount: 150,
      gramsPerServing: 150,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'rolled-oats',
      name: 'Rolled oats (dry)',
      category: 'Grains',
      caloriesPer100g: 389,
      proteinPer100g: 16.9,
      carbsPer100g: 66.3,
      fatPer100g: 6.9,
      defaultAmount: 50,
      gramsPerServing: 50,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian'},
    ),
    FoodNutritionItem(
      id: 'couscous',
      name: 'Cooked couscous',
      category: 'Grains',
      caloriesPer100g: 112,
      proteinPer100g: 3.8,
      carbsPer100g: 23.2,
      fatPer100g: 0.2,
      defaultAmount: 150,
      gramsPerServing: 150,
      allergens: {'Wheat'},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian'},
    ),
    FoodNutritionItem(
      id: 'sweet-potato',
      name: 'Roasted sweet potato',
      category: 'Carbs',
      caloriesPer100g: 90,
      proteinPer100g: 2,
      carbsPer100g: 20.7,
      fatPer100g: 0.2,
      defaultAmount: 150,
      gramsPerServing: 150,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'whole-wheat-toast',
      name: 'Whole wheat toast',
      category: 'Grains',
      caloriesPer100g: 247,
      proteinPer100g: 13,
      carbsPer100g: 41,
      fatPer100g: 3.4,
      defaultAmount: 60,
      gramsPerPiece: 30,
      gramsPerServing: 60,
      allergens: {'Wheat'},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian'},
    ),
    FoodNutritionItem(
      id: 'avocado',
      name: 'Avocado',
      category: 'Healthy Fats',
      caloriesPer100g: 160,
      proteinPer100g: 2,
      carbsPer100g: 8.5,
      fatPer100g: 14.7,
      defaultAmount: 40,
      gramsPerPiece: 150,
      gramsPerServing: 50,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'olive-oil',
      name: 'Olive oil',
      category: 'Healthy Fats',
      caloriesPer100g: 884,
      proteinPer100g: 0,
      carbsPer100g: 0,
      fatPer100g: 100,
      defaultAmount: 10,
      defaultUnit: 'ml',
      gramsPerServing: 15,
      gramsPerPiece: 15,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'tahini',
      name: 'Tahini dressing',
      category: 'Healthy Fats',
      caloriesPer100g: 595,
      proteinPer100g: 17,
      carbsPer100g: 21,
      fatPer100g: 54,
      defaultAmount: 20,
      gramsPerServing: 20,
      allergens: {'Sesame'},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'almonds',
      name: 'Almonds',
      category: 'Nuts & Seeds',
      caloriesPer100g: 579,
      proteinPer100g: 21.2,
      carbsPer100g: 21.6,
      fatPer100g: 49.9,
      defaultAmount: 25,
      gramsPerServing: 28,
      allergens: {'Tree nuts'},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'peanut-butter',
      name: 'Peanut butter',
      category: 'Nuts & Seeds',
      caloriesPer100g: 588,
      proteinPer100g: 25,
      carbsPer100g: 20,
      fatPer100g: 50,
      defaultAmount: 20,
      gramsPerServing: 32,
      allergens: {'Peanuts'},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'chia-seeds',
      name: 'Chia seeds',
      category: 'Nuts & Seeds',
      caloriesPer100g: 486,
      proteinPer100g: 16.5,
      carbsPer100g: 42.1,
      fatPer100g: 30.7,
      defaultAmount: 15,
      gramsPerServing: 15,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'mixed-vegetables',
      name: 'Mixed vegetables',
      category: 'Vegetables',
      caloriesPer100g: 45,
      proteinPer100g: 2.2,
      carbsPer100g: 8.8,
      fatPer100g: 0.3,
      defaultAmount: 100,
      gramsPerServing: 100,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'broccoli',
      name: 'Steamed broccoli',
      category: 'Vegetables',
      caloriesPer100g: 35,
      proteinPer100g: 2.4,
      carbsPer100g: 7.2,
      fatPer100g: 0.4,
      defaultAmount: 100,
      gramsPerServing: 100,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'spinach',
      name: 'Baby spinach',
      category: 'Vegetables',
      caloriesPer100g: 23,
      proteinPer100g: 2.9,
      carbsPer100g: 3.6,
      fatPer100g: 0.4,
      defaultAmount: 80,
      gramsPerServing: 80,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'berries',
      name: 'Mixed berries',
      category: 'Fruits',
      caloriesPer100g: 57,
      proteinPer100g: 0.7,
      carbsPer100g: 14.5,
      fatPer100g: 0.3,
      defaultAmount: 100,
      gramsPerServing: 100,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'banana',
      name: 'Banana',
      category: 'Fruits',
      caloriesPer100g: 89,
      proteinPer100g: 1.1,
      carbsPer100g: 22.8,
      fatPer100g: 0.3,
      defaultAmount: 120,
      gramsPerPiece: 120,
      gramsPerServing: 120,
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'feta-cheese',
      name: 'Feta cheese',
      category: 'Dairy',
      caloriesPer100g: 264,
      proteinPer100g: 14.2,
      carbsPer100g: 4.1,
      fatPer100g: 21.3,
      defaultAmount: 30,
      gramsPerServing: 30,
      allergens: {'Milk'},
      dietaryTags: {'vegetarian', 'pescatarian', 'gluten-free'},
    ),
    FoodNutritionItem(
      id: 'shrimp',
      name: 'Grilled shrimp',
      category: 'Seafood',
      caloriesPer100g: 99,
      proteinPer100g: 24,
      carbsPer100g: 0.2,
      fatPer100g: 0.3,
      defaultAmount: 120,
      gramsPerServing: 120,
      allergens: {'Shellfish'},
      dietaryTags: {'pescatarian', 'high-protein', 'gluten-free'},
    ),
  ];

  @override
  Future<List<FoodNutritionItem>> getAllFoods() async => catalog;

  @override
  Future<List<FoodNutritionItem>> searchFoods(String query) async {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return catalog;
    return catalog
        .where(
          (item) =>
              item.name.toLowerCase().contains(clean) ||
              item.category.toLowerCase().contains(clean),
        )
        .toList(growable: false);
  }

  @override
  Future<FoodNutritionItem?> findBestMatch(String foodName) async {
    final clean = foodName.trim().toLowerCase();
    if (clean.isEmpty) return null;
    for (final item in catalog) {
      final itemName = item.name.toLowerCase();
      if (itemName == clean ||
          itemName.contains(clean) ||
          clean.contains(itemName)) {
        return item;
      }
    }
    // Partial keyword match (e.g. "chicken breast" -> "Grilled chicken")
    final tokens = clean.split(RegExp(r'\s+')).where((t) => t.length >= 3);
    for (final token in tokens) {
      for (final item in catalog) {
        if (item.name.toLowerCase().contains(token)) {
          return item;
        }
      }
    }
    return null;
  }

  @override
  Future<Set<String>> getFavoriteFoodIds() async {
    if (_favoritesRemote == null) return _localFavoriteFoodIds();
    while (true) {
      final scope = _currentScope;
      final favorites = await _remoteFavoritesFor(scope);
      if (favorites != null && scope == _currentScope) {
        return Set<String>.unmodifiable(favorites);
      }
      // The account changed while loading: read the new account's set.
    }
  }

  @override
  Future<Set<String>> toggleFavoriteFood(String foodId) async {
    final remote = _favoritesRemote;
    if (remote == null) return _toggleLocalFavorite(foodId);

    // The whole operation stays on the account signed in when it started.
    final scope = _currentScope;
    final favorites = await _remoteFavoritesFor(scope);
    if (favorites == null || scope != _currentScope) {
      // The account changed meanwhile: nothing is written for either one.
      return getFavoriteFoodIds();
    }
    final updated = {...favorites};
    final wasFavorite = !updated.add(foodId);
    if (wasFavorite) updated.remove(foodId);

    if (scope == _guestScope) {
      _memoryFavoritesByScope[scope] = updated;
    } else {
      _remoteFavorites = updated;
      // Shown at once; Firestore sends it when online. A rejected write is
      // rolled back by Firestore and the subscription restores the set.
      final write = wasFavorite
          ? remote.remove(scope, foodId)
          : remote.add(scope, foodId);
      unawaited(write.catchError((Object _) {}));
    }
    _announceFavoritesChanged();
    return Set<String>.unmodifiable(updated);
  }

  /// [scope]'s favorites, following them in Firestore; null when another
  /// account replaced [scope] while they loaded.
  Future<Set<String>?> _remoteFavoritesFor(String scope) async {
    if (scope == _guestScope) {
      return _memoryFavoritesByScope.putIfAbsent(scope, () => <String>{});
    }
    if (_favoritesScope != scope) _followFavorites(scope);
    await _favoritesReady;
    return _favoritesScope == scope ? _remoteFavorites : null;
  }

  /// Replaces the previous account's subscription with [scope]'s. Ready after
  /// the first set (cached or from the server, or after
  /// [firstSnapshotTimeout]); later sets, such as changes from another
  /// device, replace it while [scope] is still followed.
  void _followFavorites(String scope) {
    unawaited(_favoritesSub?.cancel());
    _favoritesScope = scope;
    _remoteFavorites = <String>{};
    final first = Completer<void>();
    _favoritesSub = _favoritesRemote!
        .watchFavoriteFoodIds(scope)
        .listen(
          (ids) {
            if (_favoritesScope != scope) return;
            final changed =
                ids.length != _remoteFavorites.length ||
                !_remoteFavorites.containsAll(ids);
            _remoteFavorites = {...ids};
            if (!first.isCompleted) {
              first.complete();
            } else if (changed) {
              // Another device's change (this device's own toggle was
              // already announced and comes back unchanged).
              _announceFavoritesChanged();
            }
          },
          // A rejected listen (for example rules not deployed) keeps the
          // current set; loading still completes.
          onError: (Object _) {
            if (!first.isCompleted) first.complete();
          },
        );
    _favoritesReady = first.future.timeout(
      firstSnapshotTimeout,
      onTimeout: () {},
    );
  }

  final StreamController<void> _favoritesChanged =
      StreamController<void>.broadcast();

  @override
  Stream<void> get favoriteFoodsChanges => _favoritesChanged.stream;

  void _announceFavoritesChanged() {
    if (!_favoritesChanged.isClosed) _favoritesChanged.add(null);
  }

  void dispose() {
    _favoritesSub?.cancel();
    _favoritesChanged.close();
  }

  // --- Device-local favorites (no remote source) ---------------------------

  Future<Set<String>> _localFavoriteFoodIds() async {
    final key = _favoritesKey;
    final raw = await _store?.getString(key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final loaded = decoded.map((e) => e.toString()).toSet();
          _memoryFavoritesByScope[key] = loaded;
          return Set<String>.unmodifiable(loaded);
        }
      } catch (_) {}
    }
    final existing = _memoryFavoritesByScope[key] ?? const <String>{};
    return Set<String>.unmodifiable(existing);
  }

  Future<Set<String>> _toggleLocalFavorite(String foodId) async {
    final key = _favoritesKey;
    final current = Set<String>.from(await _localFavoriteFoodIds());
    if (!current.add(foodId)) {
      current.remove(foodId);
    }
    _memoryFavoritesByScope[key] = current;
    await _store?.setString(key, jsonEncode(current.toList(growable: false)));
    _announceFavoritesChanged();
    return Set<String>.unmodifiable(current);
  }
}
