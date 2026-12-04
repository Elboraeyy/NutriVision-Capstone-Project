import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../../core/storage/user_scope_gate.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../onboarding/domain/repositories/onboarding_repository.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/entities/recipe_ingredient.dart';
import '../../domain/entities/recipe_step.dart';
import '../../domain/repositories/recommendations_repository.dart';
import '../datasources/saved_recipes_remote_data_source.dart';

/// Persistent, allergy-aware implementation of [RecommendationsRepository].
///
/// Saved recipes come from [savedRecipesRemote] (Firestore, per account and
/// synced across devices) when it is given; otherwise they are stored in
/// [store] on this device. Without a signed-in account, saves with a remote
/// source stay in memory only.
class InMemoryRecommendationsRepository implements RecommendationsRepository {
  InMemoryRecommendationsRepository({
    List<Recipe>? initialRecipes,
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
    OnboardingRepository? onboardingRepository,
    SavedRecipesRemoteDataSource? savedRecipesRemote,
    this.firstSnapshotTimeout = const Duration(seconds: 10),
  }) : _recipes = initialRecipes ?? List.of(_defaultRecipes),
       _store = store,
       _authRepository = authRepository,
       _onboardingRepository = onboardingRepository,
       _savedRemote = savedRecipesRemote {
    _authSub = _authRepository?.userChanges.listen((_) {
      unawaited(reloadSavedForCurrentUser());
    });
    _profileSub = _onboardingRepository?.profileChanges.listen((_) {
      _changesController.add(null);
    });
  }

  static const _storageKeySuffix = 'saved_recipes_v1';

  final List<Recipe> _recipes;
  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  final OnboardingRepository? _onboardingRepository;
  final SavedRecipesRemoteDataSource? _savedRemote;

  /// Longest wait for the first remote list of an account; after it the
  /// list starts empty and fills in when Firestore answers.
  final Duration firstSnapshotTimeout;

  /// Saved ids, oldest first.
  final Set<String> _savedRecipeIds = {};
  StreamSubscription<List<String>>? _savedSub;
  late final UserScopeGate _gate = UserScopeGate(
    () => _authRepository?.currentScopeId ?? 'guest',
  );
  StreamSubscription<dynamic>? _authSub;
  StreamSubscription<dynamic>? _profileSub;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  static String _storageKeyFor(String scope) => 'u:$scope:$_storageKeySuffix';

  static final List<Recipe> _defaultRecipes = [
    const Recipe(
      id: 'sample-lemon-salmon-couscous',
      title: 'Lemon salmon & couscous',
      description:
          'Bright lemon, flaky salmon and a fluffy couscous base. '
          'Simple ingredients, a satisfying bowl.',
      totalTime: '25 min total',
      difficulty: 'Easy',
      proteinPerServing: '30 g protein / serving',
      calories: 420,
      protein: '30 g',
      carbs: '48 g',
      fat: '12 g',
      imageUrl:
          'https://images.unsplash.com/photo-1467003909585-2f8a72700288'
          '?auto=format&fit=crop&w=900&q=85',
      prepTime: 'Prep 10',
      cookTime: 'Cook 15 min',
      tagline: 'Per serving · Fresh, bright & satisfying',
      isFeatured: true,
      categories: ['High Protein', 'Seafood', 'Easy'],
      allergens: {'Fish', 'Wheat'},
      dietaryTags: {'pescatarian', 'high-protein'},
      mealTypes: {'Lunch', 'Dinner'},
      ingredients: [
        RecipeIngredient(name: 'Salmon fillets', amount: '240 g · 2 × 120 g'),
        RecipeIngredient(name: 'Dry couscous', amount: '100 g'),
        RecipeIngredient(name: 'Broccoli florets', amount: '160 g'),
        RecipeIngredient(name: 'Cherry tomatoes', amount: '100 g'),
        RecipeIngredient(name: 'Lemon', amount: '1 · zest & juice'),
        RecipeIngredient(name: 'Olive oil', amount: '2 small spoon'),
        RecipeIngredient(
          name: 'Salt & black pepper',
          amount: '¼ small spoon each',
        ),
        RecipeIngredient(name: 'Boiling water', amount: '120 ml'),
      ],
      steps: [
        RecipeStep(
          number: '1',
          title: 'Prep the oven & vegetables',
          description:
              'Heat the oven to 200°C / 180°C fan. Pat the salmon dry. '
              'Cut the broccoli into small florets and halve the tomatoes. '
              'Zest and juice the lemon.',
        ),
        RecipeStep(
          number: '2',
          title: 'Season & roast',
          description:
              'Place salmon, broccoli and tomatoes on a lined tray. '
              'Toss with 2 small spoon olive oil, half the lemon juice, all the zest, '
              '¼ small spoon salt and ¼ small spoon pepper. Roast for 12–15 min, until salmon '
              'reaches 63°C in the thickest part and vegetables are tender.',
        ),
        RecipeStep(
          number: '3',
          title: 'Fluff the couscous',
          description:
              'While the tray roasts, put 100 g couscous in a heatproof bowl. '
              'Pour over 120 ml boiling water. Cover for 5 min, or follow pack '
              'directions, then fluff with a fork. Stir in the remaining lemon juice.',
        ),
        RecipeStep(
          number: '4',
          title: 'Plate & enjoy',
          description:
              'Divide couscous and vegetables equally between 2 bowls. '
              'Add one 120 g salmon fillet to each. Serve warm. '
              'Refrigerate leftovers within 2 hours and eat within 2 days.',
        ),
      ],
    ),
    const Recipe(
      id: 'sample-chicken-quinoa-bowl',
      title: 'Chicken & quinoa bowl',
      description:
          'Warm fluffy quinoa, marinated grilled chicken breast, and crisp garden veggies.',
      totalTime: '30 min · Easy',
      difficulty: 'Easy',
      proteinPerServing: '40 g protein / serving',
      calories: 520,
      protein: '40 g',
      carbs: '42 g',
      fat: '14 g',
      imageUrl:
          'https://images.unsplash.com/photo-1546069901-ba9599a7e63c'
          '?auto=format&fit=crop&w=900&q=85',
      prepTime: 'Prep 15',
      cookTime: 'Cook 15 min',
      tagline: 'Per serving · High protein & energizing',
      isFeatured: false,
      categories: ['High Protein', 'Poultry', 'Bowl'],
      allergens: {},
      dietaryTags: {'high-protein', 'gluten-free'},
      mealTypes: {'Lunch', 'Dinner'},
      ingredients: [
        RecipeIngredient(name: 'Chicken breast', amount: '250 g'),
        RecipeIngredient(name: 'Quinoa', amount: '120 g'),
        RecipeIngredient(name: 'Cucumber', amount: '1 medium'),
        RecipeIngredient(name: 'Cherry tomatoes', amount: '80 g'),
        RecipeIngredient(name: 'Avocado', amount: '½ sliced'),
        RecipeIngredient(name: 'Olive oil', amount: '1 large spoon'),
      ],
      steps: [
        RecipeStep(
          number: '1',
          title: 'Cook quinoa',
          description:
              'Rinse quinoa and simmer in salted water for 15 minutes.',
        ),
        RecipeStep(
          number: '2',
          title: 'Grill chicken',
          description:
              'Season chicken breast with herbs, garlic, and grill until cooked through.',
        ),
        RecipeStep(
          number: '3',
          title: 'Assemble bowl',
          description:
              'Layer warm quinoa with sliced chicken, crisp cucumber, tomatoes, and avocado.',
        ),
      ],
    ),
    const Recipe(
      id: 'sample-roasted-chickpea-crunch',
      title: 'Roasted chickpea crunch',
      description:
          'Crispy spiced chickpeas tossed with baby spinach, creamy tahini dressing, and toasted seeds.',
      totalTime: '20 min · Easy',
      difficulty: 'Easy',
      proteinPerServing: '18 g protein / serving',
      calories: 390,
      protein: '18 g',
      carbs: '45 g',
      fat: '11 g',
      imageUrl:
          'https://images.unsplash.com/photo-1512621776951-a57141f2eefd'
          '?auto=format&fit=crop&w=900&q=85',
      prepTime: 'Prep 5',
      cookTime: 'Cook 15 min',
      tagline: 'Per serving · Plant powered & fiber rich',
      isFeatured: false,
      categories: ['Vegetarian', 'Quick & Easy', 'Fiber Rich'],
      allergens: {'Sesame'},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
      mealTypes: {'Lunch', 'Dinner', 'Snack'},
      ingredients: [
        RecipeIngredient(name: 'Chickpeas', amount: '240 g rinsed'),
        RecipeIngredient(name: 'Baby spinach', amount: '100 g'),
        RecipeIngredient(name: 'Tahini', amount: '2 large spoon'),
        RecipeIngredient(name: 'Lemon juice', amount: '1 large spoon'),
        RecipeIngredient(name: 'Cumin & paprika', amount: '½ small spoon each'),
        RecipeIngredient(name: 'Olive oil', amount: '1 small spoon'),
      ],
      steps: [
        RecipeStep(
          number: '1',
          title: 'Roast chickpeas',
          description:
              'Toss chickpeas with olive oil and spices. Roast at 200°C for 15 minutes until crunchy.',
        ),
        RecipeStep(
          number: '2',
          title: 'Mix dressing',
          description:
              'Whisk tahini with fresh lemon juice and a splash of warm water.',
        ),
        RecipeStep(
          number: '3',
          title: 'Combine & serve',
          description:
              'Toss spinach with warm crunchy chickpeas and drizzle with tahini dressing.',
        ),
      ],
    ),
    const Recipe(
      id: 'sample-berry-oats-bowl',
      title: 'Berry & protein oats',
      description:
          'Creamy rolled oats simmered with mixed berries and chia seeds for steady morning energy.',
      totalTime: '12 min · Easy',
      difficulty: 'Easy',
      proteinPerServing: '22 g protein / serving',
      calories: 380,
      protein: '22 g',
      carbs: '54 g',
      fat: '9 g',
      imageUrl:
          'https://images.unsplash.com/photo-1517673400267-0251440c45dc'
          '?auto=format&fit=crop&w=900&q=85',
      prepTime: 'Prep 4',
      cookTime: 'Cook 8 min',
      tagline: 'Per serving · Balanced morning fuel',
      isFeatured: false,
      categories: ['Breakfast', 'Vegetarian', 'Quick & Easy'],
      allergens: {},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian'},
      mealTypes: {'Breakfast', 'Snack'},
      ingredients: [
        RecipeIngredient(name: 'Rolled oats', amount: '60 g'),
        RecipeIngredient(name: 'Mixed berries', amount: '100 g'),
        RecipeIngredient(name: 'Chia seeds', amount: '15 g'),
        RecipeIngredient(name: 'Unsweetened oat milk', amount: '200 ml'),
      ],
      steps: [
        RecipeStep(
          number: '1',
          title: 'Simmer oats',
          description:
              'Heat oats with oat milk over medium-low heat for 6 minutes until creamy.',
        ),
        RecipeStep(
          number: '2',
          title: 'Top with berries & chia',
          description: 'Fold in chia seeds and top with fresh mixed berries.',
        ),
      ],
    ),
    const Recipe(
      id: 'sample-mediterranean-lentil-bowl',
      title: 'Mediterranean lentil & rice bowl',
      description:
          'Hearty herb lentils, brown rice, cucumber, and roasted peppers with lemon-olive oil dressing.',
      totalTime: '25 min · Easy',
      difficulty: 'Easy',
      proteinPerServing: '24 g protein / serving',
      calories: 460,
      protein: '24 g',
      carbs: '64 g',
      fat: '11 g',
      imageUrl:
          'https://images.unsplash.com/photo-1540420773420-3366772f4999'
          '?auto=format&fit=crop&w=900&q=85',
      prepTime: 'Prep 10',
      cookTime: 'Cook 15 min',
      tagline: 'Per serving · Allergen-friendly & plant-rich',
      isFeatured: false,
      categories: ['Vegan', 'Allergen Friendly', 'Fiber Rich'],
      allergens: {},
      dietaryTags: {'vegan', 'vegetarian', 'pescatarian', 'gluten-free'},
      mealTypes: {'Lunch', 'Dinner'},
      ingredients: [
        RecipeIngredient(name: 'Cooked lentils', amount: '180 g'),
        RecipeIngredient(name: 'Brown rice', amount: '150 g'),
        RecipeIngredient(name: 'Baby spinach', amount: '80 g'),
        RecipeIngredient(name: 'Avocado', amount: '40 g'),
        RecipeIngredient(name: 'Olive oil & lemon', amount: '1 large spoon'),
      ],
      steps: [
        RecipeStep(
          number: '1',
          title: 'Warm lentils and rice',
          description:
              'Warm cooked lentils and brown rice with cumin and herbs.',
        ),
        RecipeStep(
          number: '2',
          title: 'Toss & serve',
          description:
              'Serve over fresh baby spinach with sliced avocado and lemon dressing.',
        ),
      ],
    ),
    const Recipe(
      id: 'sample-greek-yogurt-chia-parfait',
      title: 'Greek yogurt & berry parfait',
      description:
          'High-protein Greek yogurt layered with berries, oats, and chia seeds.',
      totalTime: '5 min · Easy',
      difficulty: 'Easy',
      proteinPerServing: '26 g protein / serving',
      calories: 310,
      protein: '26 g',
      carbs: '34 g',
      fat: '7 g',
      imageUrl:
          'https://images.unsplash.com/photo-1488477181946-6428a0291777'
          '?auto=format&fit=crop&w=900&q=85',
      prepTime: 'Prep 5',
      cookTime: 'No cook',
      tagline: 'Per serving · Fast high-protein snack or breakfast',
      isFeatured: false,
      categories: ['High Protein', 'Breakfast', 'Quick & Easy'],
      allergens: {'Milk'},
      dietaryTags: {'vegetarian', 'pescatarian', 'high-protein'},
      mealTypes: {'Breakfast', 'Snack'},
      ingredients: [
        RecipeIngredient(name: 'Greek yogurt', amount: '200 g'),
        RecipeIngredient(name: 'Mixed berries', amount: '100 g'),
        RecipeIngredient(name: 'Rolled oats', amount: '25 g'),
        RecipeIngredient(name: 'Chia seeds', amount: '10 g'),
      ],
      steps: [
        RecipeStep(
          number: '1',
          title: 'Layer parfait',
          description:
              'Spoon Greek yogurt into a bowl and layer with berries, oats, and chia.',
        ),
      ],
    ),
  ];

  @override
  Stream<void> get changes => _changesController.stream;

  @override
  Future<void> initialize() async {
    if (_gate.isCurrent) return;
    await _gate.ensureLoaded(_loadSaved);
    _notify();
  }

  /// Reloads the saved recipes of the signed-in account (on account changes).
  Future<void> reloadSavedForCurrentUser() async {
    _gate.invalidate();
    await _gate.ensureLoaded(_loadSaved);
    _notify();
  }

  Future<void Function()> _loadSaved(String scope) async {
    if (_savedRemote != null) return _watchRemoteSaved(scope);
    final store = _store;
    if (store == null) return () {};
    final raw = await store.getString(_storageKeyFor(scope));
    final decoded = SharedPreferencesKeyValueStore.tryDecodeList(raw);
    return () {
      _savedRecipeIds.clear();
      if (decoded != null) {
        _savedRecipeIds.addAll(decoded.map((e) => e.toString()));
      }
    };
  }

  /// Follows [scope]'s saved list in Firestore, replacing any previous
  /// account's subscription. Resolves with the first list (cached or from the
  /// server, or empty after [firstSnapshotTimeout]); later lists, such as
  /// saves from another device, are applied while [scope] is still loaded.
  Future<void Function()> _watchRemoteSaved(String scope) async {
    final remote = _savedRemote!;
    await _savedSub?.cancel();
    _savedSub = null;
    if (scope == _guestScope) return _savedRecipeIds.clear;

    List<String>? latest;
    final first = Completer<void>();
    _savedSub = remote
        .watchSavedRecipeIds(scope)
        .listen(
          (ids) {
            latest = ids;
            if (!first.isCompleted) first.complete();
            // Once loaded (also after a timeout), apply lists directly.
            if (_gate.loadedScope == scope) {
              _replaceSaved(ids);
              _notify();
            }
          },
          // A rejected listen (for example rules not deployed) keeps the
          // current list; the load still completes.
          onError: (Object _) {
            if (!first.isCompleted) first.complete();
          },
        );
    await first.future.timeout(firstSnapshotTimeout, onTimeout: () {});
    return () => _replaceSaved(latest ?? const []);
  }

  void _replaceSaved(List<String> ids) {
    _savedRecipeIds
      ..clear()
      ..addAll(ids);
  }

  void _notify() {
    if (!_changesController.isClosed) _changesController.add(null);
  }

  static const _guestScope = 'guest';

  /// Ensures [_savedRecipeIds] belongs to the signed-in account and returns
  /// its scope. Callers must change the set before their next `await`.
  Future<String> _ensureInitialized() async {
    if ((_store != null || _savedRemote != null) && !_gate.isCurrent) {
      await initialize();
    }
    return _gate.ensureLoaded(_loadSaved);
  }

  /// Saves the ids under [scope]; the set is encoded before any `await`.
  Future<void> _persistSaved(String scope) async {
    final store = _store;
    if (store == null) return;
    await store.setString(
      _storageKeyFor(scope),
      jsonEncode(_savedRecipeIds.toList(growable: false)),
    );
  }

  List<Recipe> _personalizedRecipes() {
    final profile = _onboardingRepository?.draft;
    final allergies = profile?.activeAllergies ?? const <String>{};
    final diets = profile?.dietaryPreferences ?? const <String>{};
    final favorites =
        profile?.favoriteFoods.map((e) => e.toLowerCase()).toSet() ??
        const <String>{};

    final safe = _recipes
        .where((r) => r.isSafeFor(allergies))
        .where((r) => r.matchesDiet(diets))
        .toList();

    final pool = safe.isNotEmpty
        ? safe
        : _recipes.where((r) => r.isSafeFor(allergies)).toList();

    final list = (pool.isNotEmpty ? pool : List<Recipe>.of(_recipes));
    list.sort((a, b) {
      final aFav = favorites.isEmpty
          ? 0
          : a.ingredients
                .where(
                  (i) => favorites.any((f) => i.name.toLowerCase().contains(f)),
                )
                .length;
      final bFav = favorites.isEmpty
          ? 0
          : b.ingredients
                .where(
                  (i) => favorites.any((f) => i.name.toLowerCase().contains(f)),
                )
                .length;
      if (aFav != bFav) return bFav.compareTo(aFav);
      if (a.isFeatured != b.isFeatured) return a.isFeatured ? -1 : 1;
      return b.proteinGrams.compareTo(a.proteinGrams);
    });

    return list
        .asMap()
        .entries
        .map(
          (entry) => entry.value.copyWith(
            isFeatured: entry.key == 0,
            isSaved: _savedRecipeIds.contains(entry.value.id),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<List<Recipe>> getRecommendedRecipes() async {
    await _ensureInitialized();
    return _personalizedRecipes();
  }

  @override
  Future<Recipe?> getRecipeById(String id) async {
    await _ensureInitialized();
    try {
      final recipe = _recipes.firstWhere((r) => r.id == id);
      return recipe.copyWith(isSaved: _savedRecipeIds.contains(recipe.id));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Recipe>> searchRecipes({
    String? query,
    List<String>? ingredients,
    int? maxCalories,
    int? minProtein,
  }) async {
    await _ensureInitialized();
    final cleanQuery = query?.trim().toLowerCase() ?? '';
    final activeIngredients =
        ingredients
            ?.map((e) => e.trim().toLowerCase())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const [];

    final basePool = _personalizedRecipes();
    return basePool
        .where((recipe) {
          if (cleanQuery.isNotEmpty) {
            final matchesTitle = recipe.title.toLowerCase().contains(
              cleanQuery,
            );
            final matchesDesc = recipe.description.toLowerCase().contains(
              cleanQuery,
            );
            final matchesIngredient = recipe.ingredients.any(
              (i) => i.name.toLowerCase().contains(cleanQuery),
            );
            if (!matchesTitle && !matchesDesc && !matchesIngredient) {
              return false;
            }
          }

          if (activeIngredients.isNotEmpty) {
            final recipeIngredients = recipe.ingredients
                .map((i) => i.name.toLowerCase())
                .toList();
            final hasAny = activeIngredients.any(
              (wanted) =>
                  recipeIngredients.any((actual) => actual.contains(wanted)),
            );
            if (!hasAny) {
              return false;
            }
          }

          if (maxCalories != null && recipe.calories > maxCalories) {
            return false;
          }

          if (minProtein != null && recipe.proteinGrams < minProtein) {
            return false;
          }

          return true;
        })
        .toList(growable: false);
  }

  @override
  Future<void> toggleSaveRecipe(String id) async {
    final scope = await _ensureInitialized();
    final wasSaved = _savedRecipeIds.contains(id);
    if (wasSaved) {
      _savedRecipeIds.remove(id);
    } else {
      _savedRecipeIds.add(id);
    }
    final remote = _savedRemote;
    if (remote == null) {
      await _persistSaved(scope);
    } else if (scope != _guestScope) {
      // Shown at once; Firestore sends it when online. A rejected write is
      // rolled back by Firestore and the subscription restores the list.
      final write = wasSaved
          ? remote.remove(scope, id)
          : remote.save(scope, id);
      unawaited(write.catchError((Object _) {}));
    }
    _notify();
  }

  @override
  Future<List<Recipe>> getSavedRecipes() async {
    await _ensureInitialized();
    // Most recently saved first; the id set keeps insertion order.
    final byId = {for (final recipe in _recipes) recipe.id: recipe};
    return _savedRecipeIds
        .toList()
        .reversed
        .map((id) => byId[id])
        .whereType<Recipe>()
        .map((r) => r.copyWith(isSaved: true))
        .toList(growable: false);
  }

  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    _savedSub?.cancel();
    _changesController.close();
  }
}
