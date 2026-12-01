import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../../../core/storage/user_scope_gate.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../domain/entities/logged_meal.dart';
import '../../domain/entities/meal_food_item.dart';
import '../../domain/entities/meal_nutrition.dart';
import '../../domain/repositories/meals_repository.dart';

/// Persistent local implementation of [MealsRepository].
///
/// Stores user-scoped logged meals in [LocalKeyValueStore] when provided,
/// emits change notifications so Home, Progress, and Meal Plan stay synchronized,
/// and supports standalone unit-test initialization via [initialMeals].
class InMemoryMealsRepository implements MealsRepository {
  InMemoryMealsRepository({
    List<LoggedMeal>? initialMeals,
    LocalKeyValueStore? store,
    AuthRepository? authRepository,
    bool seedDefaultIfEmpty = true,
  }) : _store = store,
       _authRepository = authRepository,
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

  void _notify() {
    if (!_changesController.isClosed) _changesController.add(null);
  }

  void _sortNewestFirst() {
    _meals.sort((a, b) => b.effectiveLoggedAt.compareTo(a.effectiveLoggedAt));
  }

  /// Ensures [_meals] belongs to the signed-in account and returns its scope.
  /// Callers must change [_meals] before their next `await`.
  Future<String> _ready() async {
    if (_store != null && !_gate.isCurrent) await initialize();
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
    await _ready();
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
    await _ready();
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
    return _meals
        .where((meal) {
          final dt = meal.effectiveLoggedAt;
          return !dt.isBefore(startDay) && !dt.isAfter(endDay);
        })
        .toList(growable: false);
  }

  @override
  Future<LoggedMeal?> getMealById(String id) async {
    await _ready();
    try {
      return _meals.firstWhere((meal) => meal.id == id);
    } catch (_) {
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
    await _persist(scope);
    _notify();
  }

  @override
  Future<void> deleteMeal(String id) async {
    final scope = await _ready();
    _meals.removeWhere((meal) => meal.id == id);
    await _persist(scope);
    _notify();
  }

  void dispose() {
    _authSub?.cancel();
    _changesController.close();
  }
}
