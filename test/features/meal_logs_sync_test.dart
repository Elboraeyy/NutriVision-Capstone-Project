import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/repositories/auth_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/data/datasources/meal_logs_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/meals/data/models/meal_log_document.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_food_item.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/water_tracker/data/models/water_day_document.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Phase 5 of docs/user-data-architecture.md: logged meals follow the
/// signed-in account in Firestore; the last 35 days are followed live and
/// older dates are read when asked for. Water day documents are checked
/// against the rules here; the Firestore water data source itself is covered
/// by the manual checks.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  final today = DateTime(2026, 12, 1, 12);
  DateTime daysAgo(int days) => today.subtract(Duration(days: days));

  group('meal logs in Firestore', () {
    late InMemoryAuthRepository auth;
    late InMemoryKeyValueStore store;
    late _FakeMealLogs remote;
    late InMemoryMealsRepository meals;

    InMemoryMealsRepository build({Duration? timeout}) =>
        InMemoryMealsRepository(
          store: store,
          authRepository: auth,
          seedDefaultIfEmpty: false,
          remote: remote,
          clock: () => today,
          firstSnapshotTimeout: timeout ?? const Duration(seconds: 1),
        );

    setUp(() {
      auth = InMemoryAuthRepository();
      store = InMemoryKeyValueStore();
      remote = _FakeMealLogs();
      meals = build();
    });

    tearDown(() => meals.dispose());

    Future<List<String>> recentIds() async =>
        (await meals.getRecentMeals()).map((m) => m.id).toList();

    test('a new meal goes to the signed-in account, not the device', () async {
      await _signIn(auth, 'a@test.com');
      await meals.initialize();

      await meals.saveMeal(_meal('meal-1', today));

      expect(remote.writes, ['save a@test.com meal-1 new']);
      expect(await recentIds(), ['meal-1']);
      expect(await store.getKeys(), isEmpty);
    });

    test('editing a recent meal keeps its createdAt', () async {
      remote.seed('a@test.com', [_meal('meal-1', daysAgo(2))]);
      await _signIn(auth, 'a@test.com');
      await meals.initialize();

      await meals.saveMeal(
        _meal('meal-1', daysAgo(2)).copyWith(name: 'Edited'),
      );

      expect(remote.writes, ['save a@test.com meal-1 edit']);
      expect((await meals.getMealById('meal-1'))?.name, 'Edited');
    });

    test('editing a meal older than the window looks it up first', () async {
      remote.seed('a@test.com', [_meal('old', daysAgo(60))]);
      await _signIn(auth, 'a@test.com');
      await meals.initialize();
      expect(await recentIds(), isEmpty, reason: 'outside the 35-day window');

      await meals.saveMeal(_meal('old', daysAgo(60)).copyWith(name: 'Edited'));
      await meals.saveMeal(_meal('new-old', daysAgo(50)));

      expect(remote.writes, [
        'save a@test.com old edit',
        'save a@test.com new-old new',
      ]);
    });

    test('older dates and meals are read from Firestore', () async {
      remote.seed('a@test.com', [
        _meal('old', daysAgo(60)),
        _meal('recent', daysAgo(1)),
      ]);
      await _signIn(auth, 'a@test.com');
      await meals.initialize();

      final day = await meals.getMealsForDate(daysAgo(60));
      final range = await meals.getMealsInRange(daysAgo(70), daysAgo(40));
      final byId = await meals.getMealById('old');

      expect(day.map((m) => m.id), ['old']);
      expect(range.map((m) => m.id), ['old']);
      expect(byId?.id, 'old');
      expect(await recentIds(), ['recent']);
    });

    test('an older date falls back to the recent list when offline', () async {
      await _signIn(auth, 'a@test.com');
      await meals.initialize();
      remote.failReads = true;

      expect(await meals.getMealsForDate(daysAgo(60)), isEmpty);
      expect(await meals.getMealById('missing'), isNull);
    });

    test('each account sees only its own meals', () async {
      await _signIn(auth, 'a@test.com');
      await meals.saveMeal(_meal('meal-a', today));

      await _signIn(auth, 'b@test.com');
      expect(await recentIds(), isEmpty);
      await meals.saveMeal(_meal('meal-b', today));

      expect(remote.idsOf('a@test.com'), ['meal-a']);
      expect(remote.idsOf('b@test.com'), ['meal-b']);
      await _signIn(auth, 'a@test.com');
      expect(await recentIds(), ['meal-a']);
    });

    test('a meal logged on another device appears without a restart', () async {
      await _signIn(auth, 'a@test.com');
      await meals.initialize();
      var changes = 0;
      final sub = meals.changes.listen((_) => changes++);

      remote.otherDevice('a@test.com', _meal('phone', daysAgo(1)));
      await _settle();

      expect(changes, greaterThan(0));
      expect(await recentIds(), ['phone']);
      await sub.cancel();
    });

    test('an update for the previous account is ignored', () async {
      await _signIn(auth, 'a@test.com');
      await meals.initialize();
      await _signIn(auth, 'b@test.com');
      expect(await recentIds(), isEmpty);

      remote.otherDevice('a@test.com', _meal('meal-a', today));
      await _settle();

      expect(await recentIds(), isEmpty);
    });

    test('the first list after a slow start is applied', () async {
      remote.answerOnListen = false;
      final slow = build(timeout: const Duration(milliseconds: 20));
      addTearDown(slow.dispose);
      await _signIn(auth, 'a@test.com');
      await slow.initialize();
      expect(await slow.getRecentMeals(), isEmpty);

      remote.otherDevice('a@test.com', _meal('late', today));
      await _settle();

      expect((await slow.getRecentMeals()).map((m) => m.id), ['late']);
    });

    test('deleting removes the document', () async {
      remote.seed('a@test.com', [_meal('meal-1', today)]);
      await _signIn(auth, 'a@test.com');
      await meals.initialize();

      await meals.deleteMeal('meal-1');

      expect(remote.writes, ['delete a@test.com meal-1']);
      expect(await recentIds(), isEmpty);
    });

    test('without an account meals stay in memory only', () async {
      await meals.saveMeal(_meal('meal-1', today));

      expect(await recentIds(), ['meal-1']);
      expect(remote.writes, isEmpty);
      expect(await store.getKeys(), isEmpty);
    });
  });

  group('meal log document', () {
    test('fields match firestore.rules; createdAt only for new meals', () {
      final rule = _functionFields('isMealLog');
      expect(rule.allowed, MealLogDocument.fields);

      final created = MealLogDocument.toFirestore(
        _meal('meal-1', today),
        serverTimestamp: 'server',
        isNew: true,
      );
      final edited = MealLogDocument.toFirestore(
        _meal('meal-1', today),
        serverTimestamp: 'server',
        isNew: false,
      );
      expect(created.keys.toSet(), MealLogDocument.fields);
      expect(rule.required.difference(created.keys.toSet()), isEmpty);
      expect(edited.containsKey(MealLogDocument.createdAtField), isFalse);
      expect(created[MealLogDocument.loggedAtField], isA<DateTime>());
    });

    test('values are brought within the rules', () {
      final meal = _meal('meal-1', today).copyWith(
        name: 'n' * 300,
        imageUrl: 'u' * 3000,
        nutrition: const MealNutrition(
          calories: 99999,
          protein: '1 g',
          carbs: '1 g',
          fat: '1 g',
        ),
        foods: List.generate(60, (i) => _food('food $i')),
        recipeId: 'r' * 200,
      );
      final data = MealLogDocument.toFirestore(
        meal,
        serverTimestamp: 'server',
        isNew: true,
      );
      expect((data['name']! as String).length, 200);
      expect(data['imageUrl'], '');
      expect((data['nutrition']! as Map)['calories'], 20000);
      expect(data['foods'], hasLength(50));
      expect(data['recipeId'], isNull);
    });

    test('a stored meal reads back unchanged', () {
      final meal = _meal('meal-1', today);
      final data = MealLogDocument.toFirestore(
        meal,
        serverTimestamp: 'server',
        isNew: true,
      );
      // Firestore returns untyped maps and lists.
      final stored = <Object?, Object?>{
        ...data,
        'nutrition': Map<Object?, Object?>.from(data['nutrition']! as Map),
        'foods': [
          for (final f in data['foods']! as List)
            Map<Object?, Object?>.from(f as Map),
        ],
      };

      final read = MealLogDocument.fromFirestore('meal-1', stored);

      expect(read.toJson(), meal.toJson());
    });
  });

  group('water day document', () {
    test('fields match firestore.rules; the goal stays within them', () {
      final rule = _functionFields('isWaterDay');
      expect(rule.allowed, WaterDayDocument.fields);
      expect(rule.required, WaterDayDocument.fields);
      final payload = WaterDayDocument.payload(
        date: '2026-12-01',
        goalMl: 99999,
        consumed: 250,
        serverTimestamp: 'server',
      );
      expect(payload.keys.toSet(), WaterDayDocument.fields);
      expect(payload[WaterDayDocument.goalField], WaterDayDocument.maxGoalMl);
      expect(WaterDayDocument.goalWithinRules(0), WaterDayDocument.minGoalMl);
      expect(
        File('firestore.rules').readAsStringSync(),
        contains(
          'isIntIn(data.consumedMl, 0, ${WaterDayDocument.maxConsumedMl})',
        ),
      );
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

MealFoodItem _food(String name) => MealFoodItem(
  name: name,
  amount: '100',
  caloriesPer100g: 120,
  proteinPer100g: 4,
  carbsPer100g: 21,
  fatPer100g: 2,
);

LoggedMeal _meal(String id, DateTime loggedAt) => LoggedMeal(
  id: id,
  name: 'Lunch bowl',
  category: 'Lunch',
  timeLabel: 'Today · 12:00 PM',
  servingLabel: '1 item',
  imageUrl: '',
  nutrition: const MealNutrition(
    calories: 520,
    protein: '40 g',
    carbs: '42 g',
    fat: '14 g',
  ),
  foods: [_food('Quinoa')],
  loggedAt: loggedAt,
);

/// The required and allowed field lists of a validator in firestore.rules.
({Set<String> required, Set<String> allowed}) _functionFields(String name) {
  final rules = File('firestore.rules').readAsStringSync();
  final start = rules.indexOf('function $name(');
  expect(start, isNonNegative, reason: name);
  final match = RegExp(
    r'hasFields\(\w+,\s*\[([^\]]*)\],\s*\[([^\]]*)\]\)',
  ).firstMatch(rules.substring(start))!;
  Set<String> names(String list) =>
      RegExp(r"'([A-Za-z]+)'").allMatches(list).map((m) => m.group(1)!).toSet();
  return (required: names(match.group(1)!), allowed: names(match.group(2)!));
}

/// Firestore-like meal logs: per-account documents, live window listeners.
class _FakeMealLogs implements MealLogsRemoteDataSource {
  final Map<String, Map<String, LoggedMeal>> _meals = {};
  final Map<String, List<(DateTime, StreamController<List<LoggedMeal>>)>>
  _listeners = {};
  final List<String> writes = [];

  /// When true, one-off reads fail (offline without cache).
  bool failReads = false;

  /// When false, a new listener gets nothing until the next change.
  bool answerOnListen = true;

  List<String> idsOf(String uid) =>
      (_meals[uid]?.keys ?? const <String>[]).toList();

  void seed(String uid, List<LoggedMeal> meals) =>
      _meals[uid] = {for (final meal in meals) meal.id: meal};

  void otherDevice(String uid, LoggedMeal meal) {
    (_meals[uid] ??= {})[meal.id] = meal;
    _emit(uid);
  }

  List<LoggedMeal> _since(String uid, DateTime since) => [
    for (final meal in _meals[uid]?.values ?? const <LoggedMeal>[])
      if (!meal.effectiveLoggedAt.isBefore(since)) meal,
  ];

  void _emit(String uid) {
    final listeners = _listeners[uid];
    if (listeners == null) return;
    for (final (since, listener) in List.of(listeners)) {
      if (!listener.isClosed) listener.add(_since(uid, since));
    }
  }

  @override
  Stream<List<LoggedMeal>> watchMealsSince(String uid, DateTime since) {
    late final StreamController<List<LoggedMeal>> controller;
    controller = StreamController<List<LoggedMeal>>(
      onListen: () {
        if (answerOnListen) controller.add(_since(uid, since));
      },
      onCancel: () => _listeners[uid]?.removeWhere((l) => l.$2 == controller),
    );
    _listeners.putIfAbsent(uid, () => []).add((since, controller));
    return controller.stream;
  }

  @override
  Future<List<LoggedMeal>> fetchMealsBetween(
    String uid,
    DateTime startInclusive,
    DateTime endExclusive,
  ) async {
    if (failReads) throw StateError('unavailable');
    return [
      for (final meal in _meals[uid]?.values ?? const <LoggedMeal>[])
        if (!meal.effectiveLoggedAt.isBefore(startInclusive) &&
            meal.effectiveLoggedAt.isBefore(endExclusive))
          meal,
    ];
  }

  @override
  Future<LoggedMeal?> fetchMeal(String uid, String mealId) async {
    if (failReads) throw StateError('unavailable');
    return _meals[uid]?[mealId];
  }

  @override
  Future<void> saveMeal(
    String uid,
    LoggedMeal meal, {
    required bool isNew,
  }) async {
    writes.add('save $uid ${meal.id} ${isNew ? 'new' : 'edit'}');
    (_meals[uid] ??= {})[meal.id] = meal;
    _emit(uid);
  }

  @override
  Future<void> deleteMeal(String uid, String mealId) async {
    writes.add('delete $uid $mealId');
    _meals[uid]?.remove(mealId);
    _emit(uid);
  }
}
