import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/storage/user_scope_gate.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/repositories/auth_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/nutrition_targets.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/repositories/onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/entities/profile_settings.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/data/datasources/water_local_data_source.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/data/models/water_intake_model.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/data/repositories/water_repository_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Phase 1 of docs/user-data-architecture.md: a repository must never mix two
/// accounts' data when the account changes while storage is still loading.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('UserScopeGate', () {
    test('discards a load that finished after the account changed', () async {
      var scope = 'a';
      final gate = UserScopeGate(() => scope);
      final slowA = Completer<void>();
      final applied = <String>[];

      Future<void Function()> load(String s) async {
        if (s == 'a') await slowA.future;
        return () => applied.add(s);
      }

      final first = gate.ensureLoaded(load);
      await _settle();
      scope = 'b';
      gate.invalidate();
      slowA.complete();

      expect(await first, 'b');
      expect(applied, ['b']);
      expect(gate.loadedScope, 'b');
      expect(gate.isCurrent, isTrue);
    });

    test('loads once for concurrent callers', () async {
      final gate = UserScopeGate(() => 'a');
      var loads = 0;
      Future<void Function()> load(String s) async {
        loads++;
        await _settle();
        return () {};
      }

      await Future.wait([gate.ensureLoaded(load), gate.ensureLoaded(load)]);
      expect(loads, 1);
    });
  });

  group('account switch while loading', () {
    late _GatedStore store;
    late InMemoryAuthRepository auth;

    setUp(() {
      store = _GatedStore();
      auth = InMemoryAuthRepository();
    });

    test('a meal saved for B never carries A\'s meals', () async {
      final meals = InMemoryMealsRepository(
        store: store,
        authRepository: auth,
        seedDefaultIfEmpty: false,
      );
      await _signIn(auth, 'a@test.com');
      await meals.initialize();
      await meals.saveMeal(_meal('meal-a'));

      store.hold(_mealsKey('b@test.com'));
      await _signIn(auth, 'b@test.com');
      final save = meals.saveMeal(_meal('meal-b'));
      await _settle();
      store.release(_mealsKey('b@test.com'));
      await save;
      await _settle();

      expect(_mealIds(await store.getString(_mealsKey('b@test.com'))), [
        'meal-b',
      ]);
      expect(_mealIds(await store.getString(_mealsKey('a@test.com'))), [
        'meal-a',
      ]);
      expect((await meals.getRecentMeals()).map((m) => m.id), ['meal-b']);
    });

    test('a recipe saved for B never carries A\'s saved recipes', () async {
      final recipes = InMemoryRecommendationsRepository(
        store: store,
        authRepository: auth,
      );
      await _signIn(auth, 'a@test.com');
      await recipes.initialize();
      await recipes.toggleSaveRecipe('sample-lemon-salmon-couscous');

      const keyB = 'u:b@test.com:saved_recipes_v1';
      store.hold(keyB);
      await _signIn(auth, 'b@test.com');
      final toggle = recipes.toggleSaveRecipe('sample-chicken-quinoa-bowl');
      await _settle();
      store.release(keyB);
      await toggle;
      await _settle();

      expect(jsonDecode((await store.getString(keyB))!), [
        'sample-chicken-quinoa-bowl',
      ]);
      expect(
        jsonDecode((await store.getString('u:a@test.com:saved_recipes_v1'))!),
        ['sample-lemon-salmon-couscous'],
      );
    });

    test('settings saved during a reload are kept', () async {
      final profile = InMemoryProfileRepository(
        store: store,
        authRepository: auth,
      );
      await _signIn(auth, 'a@test.com');
      await profile.initialize();

      const keyB = 'profile_settings_v1_b@test.com';
      store.hold(keyB);
      await _signIn(auth, 'b@test.com');
      const saved = ProfileSettings(mealReminders: false, reminderHour: 7);
      final save = profile.saveSettings(saved);
      await _settle();
      store.release(keyB);
      await save;
      await _settle();

      final current = await profile.getSettings();
      expect(current.mealReminders, isFalse);
      expect(current.reminderHour, 7);
      expect(
        jsonDecode((await store.getString(keyB))!)['mealReminders'],
        isFalse,
      );
    });

    test('a slow reload for an earlier account never replaces the newest '
        'profile', () async {
      await store.setString(_onboardingKey('b@test.com'), _profileJson('b'));
      await store.setString(_onboardingKey('c@test.com'), _profileJson('c'));
      final onboarding = InMemoryOnboardingRepository(
        store: store,
        authRepository: auth,
      );
      await _signIn(auth, 'a@test.com');
      await onboarding.initialize();

      store.hold(_onboardingKey('b@test.com'));
      await _signIn(auth, 'b@test.com');
      await _signIn(auth, 'c@test.com');
      await _settle();
      store.release(_onboardingKey('b@test.com'));
      await onboarding.initialize();
      await _settle();

      expect(onboarding.draft.goal, 'c');
    });

    test('the water goal of A is never written for B', () async {
      await store.setString(
        _onboardingKey('a@test.com'),
        _profileJson('a', waterMl: 3000),
      );
      await store.setString(
        _onboardingKey('b@test.com'),
        _profileJson('b', waterMl: 1500),
      );
      final onboarding = InMemoryOnboardingRepository(
        store: store,
        authRepository: auth,
      );
      final water = _FakeWaterSource(auth);
      final repository = WaterRepositoryImpl(
        water,
        authRepository: auth,
        onboardingRepository: onboarding,
      );
      await _signIn(auth, 'a@test.com');
      await onboarding.initialize();
      await repository.getTodayWater();

      store.hold(_onboardingKey('b@test.com'));
      await _signIn(auth, 'b@test.com');
      await _settle();
      store.release(_onboardingKey('b@test.com'));
      await _settle();
      await repository.getTodayWater();

      final goalsForB = water.goalWritesFor('b@test.com');
      expect(goalsForB, isNot(contains(3000)));
      expect(goalsForB, contains(1500));
      repository.dispose();
    });
  });

  // The account changes at an exact point inside one water operation: the
  // data source holds a call until the test has switched accounts.
  group('water operation interrupted by an account switch', () {
    late InMemoryAuthRepository auth;
    late _FakeOnboarding onboarding;
    late _FakeWaterSource water;
    late WaterRepositoryImpl repository;

    setUp(() async {
      auth = InMemoryAuthRepository();
      onboarding = _FakeOnboarding(auth, {
        'a@test.com': 3000,
        'b@test.com': 1500,
      });
      water = _FakeWaterSource(auth);
      repository = WaterRepositoryImpl(
        water,
        authRepository: auth,
        onboardingRepository: onboarding,
      );
      await _signIn(auth, 'a@test.com');
      water.clearLog();
    });

    tearDown(() => repository.dispose());

    test('switch between reading the goal and writing it', () async {
      // A's stored goal differs from A's target (3000), so the operation
      // must write the goal. The target is read, then the stored-goal read
      // is held; B signs in before the goal write.
      water.seedGoal('a@test.com', 2000);
      water.holdNextRead();
      final result = repository.getTodayWater();
      await _settle();
      expect(water.isHoldingRead, isTrue);

      await _signIn(auth, 'b@test.com');
      water.releaseRead();
      final intake = await result;
      await _settle();

      expect(water.goalWritesFor('b@test.com'), isNot(contains(3000)));
      expect(water.goalWritesFor('a@test.com'), everyElement(3000));
      // The caller receives B's data, never A's.
      expect(intake.goalMl, 1500);
    });

    test('switch while adding water', () async {
      water.holdNextWrite();
      final result = repository.addWater(250);
      await _settle();
      expect(water.isHoldingWrite, isTrue);

      await _signIn(auth, 'b@test.com');
      water.releaseWrite();
      final intake = await result;
      await _settle();

      expect(water.consumedFor('a@test.com'), 250);
      expect(water.consumedFor('b@test.com'), 0);
      expect(intake.consumedMl, 0);
      expect(intake.goalMl, 1500);
    });

    test('a profile change delivered after a switch', () async {
      // A's profile event is queued, then B signs in before it is delivered.
      onboarding.emitCurrent();
      unawaited(auth.signIn(email: 'b@test.com', password: 'password1'));
      await _settle();

      expect(water.goalWritesFor('b@test.com'), isNot(contains(3000)));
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

String _mealsKey(String scope) => 'u:$scope:logged_meals_v1';

String _onboardingKey(String scope) => 'u:$scope:onboarding_profile_v1';

List<String> _mealIds(String? raw) => (jsonDecode(raw!) as List)
    .map((e) => (e as Map<String, dynamic>)['id'] as String)
    .toList();

LoggedMeal _meal(String id) => LoggedMeal(
  id: id,
  name: id,
  category: 'Lunch',
  timeLabel: 'Today',
  servingLabel: '1 item',
  imageUrl: '',
  nutrition: const MealNutrition(
    calories: 100,
    protein: '5 g',
    carbs: '10 g',
    fat: '2 g',
  ),
  foods: const [],
  loggedAt: DateTime(2026, 12, 1, 12),
);

String _profileJson(String goal, {int waterMl = 2000}) => jsonEncode(
  OnboardingProfile(
    goal: goal,
    customTargets: NutritionTargets(
      calories: 2000,
      proteinGrams: 100,
      carbsGrams: 200,
      fatGrams: 60,
      waterMl: waterMl,
    ),
  ).toJson(),
);

/// In-memory store whose reads of chosen keys wait until released.
class _GatedStore implements LocalKeyValueStore {
  final InMemoryKeyValueStore _inner = InMemoryKeyValueStore();
  final Map<String, Completer<void>> _holds = {};

  void hold(String key) => _holds[key] = Completer<void>();

  void release(String key) => _holds.remove(key)?.complete();

  @override
  Future<String?> getString(String key) async {
    final hold = _holds[key];
    if (hold != null) await hold.future;
    return _inner.getString(key);
  }

  @override
  Future<void> setString(String key, String value) =>
      _inner.setString(key, value);

  @override
  Future<bool?> getBool(String key) => _inner.getBool(key);

  @override
  Future<void> setBool(String key, bool value) => _inner.setBool(key, value);

  @override
  Future<int?> getInt(String key) => _inner.getInt(key);

  @override
  Future<void> setInt(String key, int value) => _inner.setInt(key, value);

  @override
  Future<void> remove(String key) => _inner.remove(key);

  @override
  Future<Set<String>> getKeys() => _inner.getKeys();
}

/// Water storage per account (the scope is the account id) that records
/// every goal write and can hold the next read or water write.
///
/// Like the real data source, a call without a scope resolves the current
/// account when it starts.
class _FakeWaterSource implements WaterLocalDataSource {
  _FakeWaterSource(this._auth);

  final AuthRepository _auth;
  final List<(String, int)> _goalWrites = [];
  final Map<String, int> _goal = {};
  final Map<String, int> _consumed = {};
  Completer<void>? _nextRead;
  Completer<void>? _nextWrite;
  Completer<void>? _heldRead;
  Completer<void>? _heldWrite;

  void holdNextRead() => _nextRead = Completer<void>();
  void holdNextWrite() => _nextWrite = Completer<void>();
  bool get isHoldingRead => _heldRead != null;
  bool get isHoldingWrite => _heldWrite != null;
  void releaseRead() => _heldRead?.complete();
  void releaseWrite() => _heldWrite?.complete();

  void clearLog() => _goalWrites.clear();

  /// Stores a goal without recording it as a write.
  void seedGoal(String account, int goalMl) => _goal[account] = goalMl;

  List<int> goalWritesFor(String account) => [
    for (final (scope, goal) in _goalWrites)
      if (scope == account) goal,
  ];

  int consumedFor(String account) => _consumed[account] ?? 0;

  WaterIntakeModel _model(String scope) => WaterIntakeModel(
    consumedMl: _consumed[scope] ?? 0,
    goalMl: _goal[scope] ?? 2000,
    date: '2026-12-01',
  );

  @override
  String currentScope() => _auth.currentScopeId;

  @override
  Future<WaterIntakeModel> getTodayWater({String? scope}) async {
    final s = scope ?? currentScope();
    final hold = _nextRead;
    _nextRead = null;
    if (hold != null) {
      _heldRead = hold;
      await hold.future;
      _heldRead = null;
    }
    return _model(s);
  }

  @override
  Future<WaterIntakeModel> addWater(int amountMl, {String? scope}) async {
    final s = scope ?? currentScope();
    final hold = _nextWrite;
    _nextWrite = null;
    if (hold != null) {
      _heldWrite = hold;
      await hold.future;
      _heldWrite = null;
    }
    _consumed[s] = (_consumed[s] ?? 0) + amountMl;
    return _model(s);
  }

  @override
  Future<WaterIntakeModel> setGoal(int goalMl, {String? scope}) async {
    final s = scope ?? currentScope();
    _goalWrites.add((s, goalMl));
    _goal[s] = goalMl;
    return _model(s);
  }

  @override
  Future<WaterIntakeModel> resetTodayWater({String? scope}) async {
    final s = scope ?? currentScope();
    _consumed[s] = 0;
    return _model(s);
  }

  @override
  Stream<WaterIntakeModel> watchDay({
    required String scope,
    required String date,
  }) => const Stream<WaterIntakeModel>.empty();
}

/// Onboarding whose loaded profile always belongs to the signed-in account;
/// [emitCurrent] queues a profile event for that account.
class _FakeOnboarding implements OnboardingRepository {
  _FakeOnboarding(this._auth, this._waterByAccount);

  final AuthRepository _auth;
  final Map<String, int> _waterByAccount;
  final StreamController<OnboardingProfile> _changes =
      StreamController<OnboardingProfile>.broadcast();

  void emitCurrent() => _changes.add(draft);

  @override
  OnboardingProfile get draft => OnboardingProfile(
    customTargets: NutritionTargets(
      calories: 2000,
      proteinGrams: 100,
      carbsGrams: 200,
      fatGrams: 60,
      waterMl: _waterByAccount[_auth.currentScopeId] ?? 2000,
    ),
  );

  @override
  NutritionTargets get effectiveTargets => draft.effectiveTargets;

  @override
  bool get isProfileAvailable => true;

  @override
  Stream<OnboardingProfile> get profileChanges => _changes.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> saveDraft(OnboardingProfile profile) async {}

  @override
  Future<void> complete(OnboardingProfile profile) async {}

  @override
  Future<void> reset() async {}
}
