import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../../core/storage/user_scope_gate.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../domain/entities/logged_meal.dart';
import '../../domain/entities/meal_food_item.dart';
import '../../domain/entities/meal_nutrition.dart';
import '../../domain/repositories/meals_repository.dart';
import '../datasources/meal_logs_remote_data_source.dart';

/// Persistent implementation of [MealsRepository].
///
/// Logged meals come from [remote] (Firestore `mealLogs`, per account and
/// synced across devices) when it is given: the last [recentWindow] is
/// followed live and is what [getRecentMeals] returns; older dates are
/// fetched when asked for. Otherwise meals are stored in [store] on this
/// device. Without a signed-in account, meals with a remote source stay in
/// memory only. Emits change notifications so Home, Progress, and Meal Plan
/// stay synchronized, and supports standalone unit-test initialization via
/// [initialMeals].
class InMemoryMealsRepository implements MealsRepository {
  InMemoryMealsRepository({
    List<LoggedMeal>? initialMeals,
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
    bool seedDefaultIfEmpty = true,
    MealLogsRemoteDataSource? remote,
    this.recentWindow = const Duration(days: 35),
    this.firstSnapshotTimeout = const Duration(seconds: 10),
    this.remoteReadTimeout = const Duration(seconds: 5),
    DateTime Function()? clock,
  }) : _store = store,
       _authRepository = authRepository,
       _remote = remote,
       _clock = clock ?? DateTime.now,
       _seedDefaultIfEmpty = seedDefaultIfEmpty,
       _meals = initialMeals != null
           ? List<LoggedMeal>.of(initialMeals)
           : (seedDefaultIfEmpty
                 ? [_buildDefaultSampleMeal()]
                 : <LoggedMeal>[]) {
    _authSub = _authRepository?.userChanges.listen((_) {
      unawaited(reloadForCurrentUser());
    });
  }

  static const _storageKeySuffix = 'logged_meals_v1';

  final LocalKeyValueStore? _store;
  final AuthRepository? _authRepository;
  final MealLogsRemoteDataSource? _remote;
  final DateTime Function() _clock;

  /// How far back the remote list is followed live (D10).
  final Duration recentWindow;

  /// Longest wait for the first remote list of an account; after it the
  /// list starts empty and fills in when Firestore answers.
  final Duration firstSnapshotTimeout;

  /// Longest wait for a one-off remote read (older dates, one meal).
  final Duration remoteReadTimeout;

  static const _guestScope = 'guest';

  StreamSubscription<List<LoggedMeal>>? _remoteSub;

  /// Start of the followed window of the loaded account (remote only).
  DateTime? _windowStart;

  final bool _seedDefaultIfEmpty;
  final List<LoggedMeal> _meals;
  late final UserScopeGate _gate = UserScopeGate(
    () => _authRepository?.currentScopeId ?? 'guest',
  );
  StreamSubscription<dynamic>? _authSub;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  static String _storageKeyFor(String scope) => 'u:$scope:$_storageKeySuffix';

  static LoggedMeal _buildDefaultSampleMeal() {
    final now = DateTime.now();
    const foods = [
      MealFoodItem(
        name: 'Grilled chicken',
        amount: '100',
        caloriesPer100g: 165,
        proteinPer100g: 31,
        carbsPer100g: 0,
        fatPer100g: 3.6,
      ),
      MealFoodItem(
        name: 'Cooked quinoa',
        amount: '150',
        caloriesPer100g: 120,
        proteinPer100g: 4.4,
        carbsPer100g: 21.3,
        fatPer100g: 1.9,
      ),
      MealFoodItem(
        name: 'Avocado',
        amount: '40',
        warning: true,
        caloriesPer100g: 160,
        proteinPer100g: 2,
        carbsPer100g: 8.5,
        fatPer100g: 14.7,
      ),
      MealFoodItem(
        name: 'Mixed vegetables',
        amount: '80',
        caloriesPer100g: 45,
        proteinPer100g: 2.2,
        carbsPer100g: 8.8,
        fatPer100g: 0.3,
      ),
    ];
    return LoggedMeal(
      id: 'sample-chicken-quinoa-bowl',
      name: 'Chicken & quinoa bowl',
      category: 'Lunch',
      timeLabel: 'Today · 12:30 PM',
      servingLabel: '4 items · Logged at 12:30 PM',
      imageUrl: 'assets/images/Chicken and quinoa bowl.png',
      nutrition: MealNutrition.fromItems(foods),
      foods: foods,
      loggedAt: DateTime(now.year, now.month, now.day, 12, 30),
    );
  }

  @override
  Stream<void> get changes => _changesController.stream;

  @override
  Future<void> initialize() async {
    if (_gate.isCurrent) return;
    await _gate.ensureLoaded(_load);
    _notify();
  }

  /// Reloads the meals of the signed-in account (called on account changes).
  Future<void> reloadForCurrentUser() async {
    _gate.invalidate();
    await _gate.ensureLoaded(_load);
    _notify();
  }

  Future<void Function()> _load(String scope) async {
    if (_remote != null) return _watchRemote(scope);
    final store = _store;
    if (store == null) return () {};
    final raw = await store.getString(_storageKeyFor(scope));
    final decoded = SharedPreferencesKeyValueStore.tryDecodeList(raw);
    return () {
      _meals.clear();
      if (decoded != null) {
        _meals.addAll(
          decoded.whereType<Map<String, dynamic>>().map(LoggedMeal.fromJson),
        );
      } else if (_seedDefaultIfEmpty) {
        _meals.add(_buildDefaultSampleMeal());
      }
      _sortNewestFirst();
    };
  }

  /// Follows [scope]'s meals of the last [recentWindow] in Firestore,
  /// replacing any previous account's subscription. Resolves with the first
  /// list (cached or from the server, or empty after
  /// [firstSnapshotTimeout]); later lists, such as meals logged on another
  /// device, are applied while [scope] is still loaded.
  Future<void Function()> _watchRemote(String scope) async {
    final remote = _remote!;
    await _remoteSub?.cancel();
    _remoteSub = null;
    if (scope == _guestScope) {
      _windowStart = null;
      return _meals.clear;
    }

    final now = _clock();
    final since = DateTime(now.year, now.month, now.day).subtract(recentWindow);
    List<LoggedMeal>? latest;
    final first = Completer<void>();
    _remoteSub = remote
        .watchMealsSince(scope, since)
        .listen(
          (meals) {
            latest = meals;
            if (!first.isCompleted) first.complete();
            // Once loaded (also after a timeout), apply lists directly.
            if (_gate.loadedScope == scope) {
              _replaceMeals(meals);
              _notify();
            }
          },
          // A rejected listen (for example rules not deployed) keeps the
          // current list; loading still completes.
          onError: (Object _) {
            if (!first.isCompleted) first.complete();
          },
        );
    await first.future.timeout(firstSnapshotTimeout, onTimeout: () {});
    return () {
      _windowStart = since;
      _replaceMeals(latest ?? const []);
    };
  }

  void _replaceMeals(List<LoggedMeal> meals) {
    _meals
      ..clear()
      ..addAll(meals);
    _sortNewestFirst();
  }

  /// Whether a date range starts before the followed window, so it must be
  /// read from Firestore.
  bool _needsRemoteRead(String scope, DateTime start) {
    final windowStart = _windowStart;
    return _remote != null &&
        scope != _guestScope &&
        windowStart != null &&
        start.isBefore(windowStart);
  }

  /// [scope]'s meals in `[start, endExclusive)` from Firestore, or null when
  /// it cannot answer (then the followed list is used).
  Future<List<LoggedMeal>?> _remoteBetween(
    String scope,
    DateTime start,
    DateTime endExclusive,
  ) async {
    try {
      return await _remote!
          .fetchMealsBetween(scope, start, endExclusive)
          .timeout(remoteReadTimeout);
    } on Object {
      return null;
    }
  }

  void _notify() {
    if (!_changesController.isClosed) _changesController.add(null);
  }

  void _sortNewestFirst() {
    _meals.sort((a, b) => b.effectiveLoggedAt.compareTo(a.effectiveLoggedAt));
  }

  /// Ensures [_meals] belongs to the signed-in account and returns its scope.
  /// Callers must change [_meals] before their next `await`.
  Future<String> _ready() async {
    if ((_store != null || _remote != null) && !_gate.isCurrent) {
      await initialize();
    }
    return _gate.ensureLoaded(_load);
  }

  /// Saves [_meals] under [scope]; the list is encoded before any `await`.
  Future<void> _persist(String scope) async {
    final store = _store;
    if (store == null) return;
    final encoded = jsonEncode(
      _meals.map((meal) => meal.toJson()).toList(growable: false),
    );
    await store.setString(_storageKeyFor(scope), encoded);
  }

  @override
  Future<List<LoggedMeal>> getRecentMeals() async {
    await _ready();
    _sortNewestFirst();
    return List.unmodifiable(_meals);
  }

  @override
  Future<List<LoggedMeal>> getMealsForDate(DateTime date) async {
    final scope = await _ready();
    final day = DateTime(date.year, date.month, date.day);
    if (_needsRemoteRead(scope, day)) {
      final remote = await _remoteBetween(
        scope,
        day,
        DateTime(date.year, date.month, date.day + 1),
      );
      if (remote != null) return remote;
    }
    return _meals
        .where((meal) {
          final dt = meal.effectiveLoggedAt;
          return dt.year == date.year &&
              dt.month == date.month &&
              dt.day == date.day;
        })
        .toList(growable: false);
  }

  @override
  Future<List<LoggedMeal>> getMealsInRange(
    DateTime startInclusive,
    DateTime endInclusive,
  ) async {
    final scope = await _ready();
    final startDay = DateTime(
      startInclusive.year,
      startInclusive.month,
      startInclusive.day,
    );
    final endDay = DateTime(
      endInclusive.year,
      endInclusive.month,
      endInclusive.day,
      23,
      59,
      59,
      999,
    );
    if (_needsRemoteRead(scope, startDay)) {
      final remote = await _remoteBetween(
        scope,
        startDay,
        endDay.add(const Duration(milliseconds: 1)),
      );
      if (remote != null) return remote;
    }
    return _meals
        .where((meal) {
          final dt = meal.effectiveLoggedAt;
          return !dt.isBefore(startDay) && !dt.isAfter(endDay);
        })
        .toList(growable: false);
  }

  @override
  Future<LoggedMeal?> getMealById(String id) async {
    final scope = await _ready();
    for (final meal in _meals) {
      if (meal.id == id) return meal;
    }
    // An older meal outside the followed window.
    if (_remote != null && scope != _guestScope) return _fetchRemote(scope, id);
    return null;
  }

  Future<LoggedMeal?> _fetchRemote(String scope, String id) async {
    try {
      return await _remote!.fetchMeal(scope, id).timeout(remoteReadTimeout);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> saveMeal(LoggedMeal meal) async {
    final scope = await _ready();
    final normalized = meal.loggedAt == null
        ? meal.copyWith(loggedAt: DateTime.now())
        : meal;
    final index = _meals.indexWhere((m) => m.id == normalized.id);
    if (index >= 0) {
      _meals[index] = normalized;
    } else {
      _meals.insert(0, normalized);
    }
    _sortNewestFirst();
    final remote = _remote;
    if (remote == null) {
      await _persist(scope);
    } else if (scope != _guestScope) {
      // New meals send createdAt; edits keep the stored one. The followed
      // window knows every recent meal; an older one is looked up.
      final isNew = index < 0 && !await _existsBeforeWindow(scope, normalized);
      // Shown at once; Firestore sends it when online. A rejected write is
      // rolled back by Firestore and the subscription restores the list.
      unawaited(
        remote
            .saveMeal(scope, normalized, isNew: isNew)
            .catchError((Object _) {}),
      );
    }
    _notify();
  }

  Future<bool> _existsBeforeWindow(String scope, LoggedMeal meal) async {
    final windowStart = _windowStart;
    if (windowStart != null && !meal.effectiveLoggedAt.isBefore(windowStart)) {
      return false;
    }
    return await _fetchRemote(scope, meal.id) != null;
  }

  @override
  Future<void> deleteMeal(String id) async {
    final scope = await _ready();
    _meals.removeWhere((meal) => meal.id == id);
    final remote = _remote;
    if (remote == null) {
      await _persist(scope);
    } else if (scope != _guestScope) {
      unawaited(remote.deleteMeal(scope, id).catchError((Object _) {}));
    }
    _notify();
  }

  void dispose() {
    _authSub?.cancel();
    _remoteSub?.cancel();
    _changesController.close();
  }
}
