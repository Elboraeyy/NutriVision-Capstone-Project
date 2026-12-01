import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/repositories/auth_repository.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/datasources/favorite_foods_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/models/favorite_food_document.dart';
import 'package:nutrivision_capstone_project/features/nutrition/data/repositories/in_memory_nutrition_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/datasources/meal_catalog_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/datasources/saved_recipes_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/models/meal_dto.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/models/saved_recipe_document.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/supabase_recommendations_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Phase 3 of docs/user-data-architecture.md: saved recipes and favorite
/// foods follow the signed-in account in Firestore. The fakes behave like
/// Firestore: they emit the cached list first, emit again on every local
/// write at once, and roll a rejected write back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  const salmon = 'sample-lemon-salmon-couscous';
  const bowl = 'sample-chicken-quinoa-bowl';

  group('saved recipes in Firestore', () {
    late InMemoryAuthRepository auth;
    late InMemoryKeyValueStore store;
    late _FakeSavedRecipes remote;
    late InMemoryRecommendationsRepository recipes;

    setUp(() {
      auth = InMemoryAuthRepository();
      store = InMemoryKeyValueStore();
      remote = _FakeSavedRecipes();
      recipes = InMemoryRecommendationsRepository(
        store: store,
        authRepository: auth,
        savedRecipesRemote: remote,
      );
    });

    tearDown(() => recipes.dispose());

    Future<List<String>> savedIds() async =>
        (await recipes.getSavedRecipes()).map((r) => r.id).toList();

    test('a save goes to the signed-in account, not the device', () async {
      await _signIn(auth, 'a@test.com');
      await recipes.initialize();

      await recipes.toggleSaveRecipe(salmon);

      expect(remote.writes, ['save a@test.com $salmon']);
      expect(remote.idsOf('a@test.com'), [salmon]);
      expect(await savedIds(), [salmon]);
      expect(await store.getKeys(), isEmpty);
    });

    test('unsaving removes the document', () async {
      remote.seed('a@test.com', [salmon]);
      await _signIn(auth, 'a@test.com');

      expect(await savedIds(), [salmon]);
      await recipes.toggleSaveRecipe(salmon);

      expect(remote.writes, ['remove a@test.com $salmon']);
      expect(await savedIds(), isEmpty);
    });

    test('each account sees only its own saved recipes', () async {
      await _signIn(auth, 'a@test.com');
      await recipes.toggleSaveRecipe(salmon);

      await _signIn(auth, 'b@test.com');
      expect(await savedIds(), isEmpty);
      await recipes.toggleSaveRecipe(bowl);

      expect(remote.idsOf('a@test.com'), [salmon]);
      expect(remote.idsOf('b@test.com'), [bowl]);

      await _signIn(auth, 'a@test.com');
      expect(await savedIds(), [salmon]);
    });

    test('a save from another device appears without a restart', () async {
      await _signIn(auth, 'a@test.com');
      await recipes.initialize();
      var changes = 0;
      final sub = recipes.changes.listen((_) => changes++);

      remote.otherDevice('a@test.com', [salmon, bowl]);
      await _settle();

      expect(changes, greaterThan(0));
      // Newest first.
      expect(await savedIds(), [bowl, salmon]);
      await sub.cancel();
    });

    test('the first list after a slow start is applied', () async {
      // Firestore answers only after the first-list wait timed out.
      remote.answerOnListen = false;
      final slow = InMemoryRecommendationsRepository(
        store: store,
        authRepository: auth,
        savedRecipesRemote: remote,
        firstSnapshotTimeout: const Duration(milliseconds: 20),
      );
      addTearDown(slow.dispose);
      await _signIn(auth, 'a@test.com');
      await slow.initialize();
      expect(await slow.getSavedRecipes(), isEmpty);

      remote.otherDevice('a@test.com', [salmon]);
      await _settle();

      expect((await slow.getSavedRecipes()).map((r) => r.id), [salmon]);
    });

    test('an update for the previous account is ignored', () async {
      await _signIn(auth, 'a@test.com');
      await recipes.initialize();
      await _signIn(auth, 'b@test.com');
      expect(await savedIds(), isEmpty);

      remote.otherDevice('a@test.com', [salmon]);
      await _settle();

      expect(await savedIds(), isEmpty);
    });

    test('offline: a save shows before the server confirms', () async {
      await _signIn(auth, 'a@test.com');
      await recipes.initialize();
      remote.serverConfirms = false;

      await recipes.toggleSaveRecipe(salmon);

      expect(await savedIds(), [salmon]);
    });

    test('a save rejected by the server is rolled back', () async {
      await _signIn(auth, 'a@test.com');
      await recipes.initialize();
      remote.rejectWrites = true;

      await recipes.toggleSaveRecipe(salmon);
      await _settle();

      expect(await savedIds(), isEmpty);
    });

    test('without an account, saves stay in memory only', () async {
      await recipes.initialize();

      await recipes.toggleSaveRecipe(salmon);

      expect(await savedIds(), [salmon]);
      expect(remote.writes, isEmpty);
      expect(await store.getKeys(), isEmpty);
    });

    test('the Supabase catalog repository uses the same remote list', () async {
      remote.seed('a@test.com', ['meal-1']);
      final supabase = SupabaseRecommendationsRepository(
        remoteDataSource: _OneMealCatalog(),
        store: store,
        authRepository: auth,
        savedRecipesRemote: remote,
      );
      await _signIn(auth, 'a@test.com');

      final saved = await supabase.getSavedRecipes();

      expect(saved.map((r) => r.id), ['meal-1']);
      supabase.dispose();
    });
  });

  group('favorite foods in Firestore', () {
    late InMemoryAuthRepository auth;
    late InMemoryKeyValueStore store;
    late _FakeFavoriteFoods remote;
    late InMemoryNutritionRepository nutrition;

    setUp(() {
      auth = InMemoryAuthRepository();
      store = InMemoryKeyValueStore();
      remote = _FakeFavoriteFoods();
      nutrition = InMemoryNutritionRepository(
        store: store,
        authRepository: auth,
        favoriteFoodsRemote: remote,
      );
    });

    tearDown(() => nutrition.dispose());

    test('starring goes to the signed-in account, not the device', () async {
      await _signIn(auth, 'a@test.com');

      final updated = await nutrition.toggleFavoriteFood('grilled-chicken');

      expect(updated, {'grilled-chicken'});
      expect(remote.writes, ['add a@test.com grilled-chicken']);
      expect(await store.getKeys(), isEmpty);

      expect(await nutrition.toggleFavoriteFood('grilled-chicken'), isEmpty);
      expect(remote.writes.last, 'remove a@test.com grilled-chicken');
    });

    test('each account sees only its own favorites', () async {
      await _signIn(auth, 'a@test.com');
      await nutrition.toggleFavoriteFood('grilled-chicken');

      await _signIn(auth, 'b@test.com');
      expect(await nutrition.getFavoriteFoodIds(), isEmpty);
      await nutrition.toggleFavoriteFood('avocado');

      expect(remote.idsOf('a@test.com'), {'grilled-chicken'});
      expect(remote.idsOf('b@test.com'), {'avocado'});
      await _signIn(auth, 'a@test.com');
      expect(await nutrition.getFavoriteFoodIds(), {'grilled-chicken'});
    });

    test('a change from another device is read next time', () async {
      await _signIn(auth, 'a@test.com');
      expect(await nutrition.getFavoriteFoodIds(), isEmpty);

      remote.otherDevice('a@test.com', {'avocado'});
      await _settle();

      expect(await nutrition.getFavoriteFoodIds(), {'avocado'});
    });

    test('an account switch during a toggle writes nothing', () async {
      await _signIn(auth, 'a@test.com');
      remote.holdFirstEmission('a@test.com');

      final toggle = nutrition.toggleFavoriteFood('grilled-chicken');
      await _settle();
      await _signIn(auth, 'b@test.com');
      remote.releaseFirstEmission('a@test.com');
      final result = await toggle;

      expect(remote.writes, isEmpty);
      expect(result, isEmpty, reason: "B's favorites are returned");
    });

    test('without an account, favorites stay in memory only', () async {
      expect(await nutrition.toggleFavoriteFood('avocado'), {'avocado'});
      expect(await nutrition.getFavoriteFoodIds(), {'avocado'});
      expect(remote.writes, isEmpty);
      expect(await store.getKeys(), isEmpty);
    });
  });

  group('documents match firestore.rules', () {
    test('saved recipe fields', () {
      final rule = _ruleFields('savedRecipes');
      expect(rule.required, SavedRecipeDocument.fields);
      expect(rule.allowed, SavedRecipeDocument.fields);
      expect(
        SavedRecipeDocument.createPayload(
          salmon,
          serverTimestamp: 'server',
        ).keys.toSet(),
        SavedRecipeDocument.fields,
      );
    });

    test('favorite food fields', () {
      final rule = _ruleFields('favoriteFoods');
      expect(rule.required, FavoriteFoodDocument.fields);
      expect(rule.allowed, FavoriteFoodDocument.fields);
      expect(
        FavoriteFoodDocument.createPayload(
          'avocado',
          serverTimestamp: 'server',
        ).keys.toSet(),
        FavoriteFoodDocument.fields,
      );
    });

    test('ids follow the rules pattern', () {
      for (final valid in [salmon, 'b6d1c1c4-0f0a-4a53-9c2b-2f3b6a1e9d10']) {
        expect(SavedRecipeDocument.isValidId(valid), isTrue, reason: valid);
        expect(FavoriteFoodDocument.isValidId(valid), isTrue, reason: valid);
      }
      for (final invalid in ['', 'a/b', 'bad id', 'x' * 129]) {
        expect(SavedRecipeDocument.isValidId(invalid), isFalse);
        expect(FavoriteFoodDocument.isValidId(invalid), isFalse);
      }
      expect(
        File('firestore.rules').readAsStringSync(),
        contains("id.matches('^[A-Za-z0-9._~-]{1,128}\$')"),
      );
    });

    test('saved order is oldest first; unconfirmed saves are newest', () {
      final ids = SavedRecipeDocument.orderedIds([
        (id: 'pending', savedAt: null),
        (id: 'new', savedAt: DateTime(2026, 12, 2)),
        (id: 'old', savedAt: DateTime(2026, 12, 1)),
        (id: 'bad id', savedAt: DateTime(2026, 1, 1)),
      ]);
      expect(ids, ['old', 'new', 'pending']);
    });
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> _signIn(AuthRepository auth, String email) async {
  await auth.signIn(email: email, password: 'password1');
  await _settle();
}

/// The required and allowed field lists of a subcollection's create rule.
({Set<String> required, Set<String> allowed}) _ruleFields(String collection) {
  final rules = File('firestore.rules').readAsStringSync();
  final start = rules.indexOf('match /$collection/');
  expect(start, isNonNegative, reason: 'rule for $collection');
  final block = rules.substring(start, rules.indexOf('allow update', start));
  final match = RegExp(
    r'hasFields\(request\.resource\.data,\s*\[([^\]]*)\],\s*\[([^\]]*)\]\)',
  ).firstMatch(block)!;
  Set<String> names(String list) =>
      RegExp(r"'([A-Za-z]+)'").allMatches(list).map((m) => m.group(1)!).toSet();
  return (required: names(match.group(1)!), allowed: names(match.group(2)!));
}

/// Firestore-like saved recipes: per-account lists, live listeners.
class _FakeSavedRecipes implements SavedRecipesRemoteDataSource {
  final Map<String, List<String>> _ids = {};
  final Map<String, List<StreamController<List<String>>>> _listeners = {};
  final List<String> writes = [];

  /// When false, writes are applied locally but never confirmed (offline).
  bool serverConfirms = true;

  /// When true, the server rejects writes and the cache is rolled back.
  bool rejectWrites = false;

  /// When false, a new listener gets nothing until the next change (a slow
  /// first answer).
  bool answerOnListen = true;

  List<String> idsOf(String uid) => List.of(_ids[uid] ?? const []);

  void seed(String uid, List<String> ids) => _ids[uid] = List.of(ids);

  void otherDevice(String uid, List<String> ids) {
    _ids[uid] = List.of(ids);
    _emit(uid);
  }

  void _emit(String uid) {
    for (final listener in List.of(_listeners[uid] ?? const [])) {
      if (!listener.isClosed) listener.add(idsOf(uid));
    }
  }

  @override
  Stream<List<String>> watchSavedRecipeIds(String uid) {
    late final StreamController<List<String>> controller;
    controller = StreamController<List<String>>(
      onListen: () {
        if (answerOnListen) controller.add(idsOf(uid));
      },
      onCancel: () => _listeners[uid]?.remove(controller),
    );
    _listeners.putIfAbsent(uid, () => []).add(controller);
    return controller.stream;
  }

  /// Applies a write to the cache at once (like Firestore), then confirms,
  /// never confirms (offline), or rejects it and rolls the cache back.
  Future<void> _write(String record, String uid, void Function() apply) {
    writes.add(record);
    final before = idsOf(uid);
    apply();
    _emit(uid);
    if (rejectWrites) {
      return Future<void>.microtask(() {
        _ids[uid] = before;
        _emit(uid);
        throw StateError('permission-denied');
      });
    }
    return serverConfirms ? Future<void>.value() : Completer<void>().future;
  }

  @override
  Future<void> save(String uid, String recipeId) => _write(
    'save $uid $recipeId',
    uid,
    () => (_ids[uid] ??= []).add(recipeId),
  );

  @override
  Future<void> remove(String uid, String recipeId) =>
      _write('remove $uid $recipeId', uid, () => _ids[uid]?.remove(recipeId));
}

/// Firestore-like favorite foods.
class _FakeFavoriteFoods implements FavoriteFoodsRemoteDataSource {
  final Map<String, Set<String>> _ids = {};
  final Map<String, List<StreamController<Set<String>>>> _listeners = {};
  final Map<String, Completer<void>> _heldFirst = {};
  final List<String> writes = [];

  Set<String> idsOf(String uid) => Set.of(_ids[uid] ?? const <String>{});

  void holdFirstEmission(String uid) => _heldFirst[uid] = Completer<void>();

  void releaseFirstEmission(String uid) => _heldFirst.remove(uid)?.complete();

  void otherDevice(String uid, Set<String> ids) {
    _ids[uid] = Set.of(ids);
    _emit(uid);
  }

  void _emit(String uid) {
    for (final listener in List.of(_listeners[uid] ?? const [])) {
      if (!listener.isClosed) listener.add(idsOf(uid));
    }
  }

  @override
  Stream<Set<String>> watchFavoriteFoodIds(String uid) {
    late final StreamController<Set<String>> controller;
    controller = StreamController<Set<String>>(
      onListen: () async {
        final hold = _heldFirst[uid];
        if (hold != null) await hold.future;
        if (!controller.isClosed) controller.add(idsOf(uid));
      },
      onCancel: () => _listeners[uid]?.remove(controller),
    );
    _listeners.putIfAbsent(uid, () => []).add(controller);
    return controller.stream;
  }

  @override
  Future<void> add(String uid, String foodId) async {
    writes.add('add $uid $foodId');
    (_ids[uid] ??= {}).add(foodId);
    _emit(uid);
  }

  @override
  Future<void> remove(String uid, String foodId) async {
    writes.add('remove $uid $foodId');
    _ids[uid]?.remove(foodId);
    _emit(uid);
  }
}

/// A catalog with one meal whose id is `meal-1`.
class _OneMealCatalog implements MealCatalogRemoteDataSource {
  @override
  Future<List<MealDto>> fetchMeals() async => [
    const MealDto(id: 'meal-1', name: 'Lentil soup'),
  ];
}
