import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/repositories/in_memory_ai_assistant_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/repositories/auth_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/datasources/meal_plans_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/models/meal_plan_document.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/data/repositories/in_memory_meal_plan_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/daily_meal_plan.dart';
import 'package:nutrivision_capstone_project/features/meal_plan/domain/entities/planned_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Phase 1 (AI chat, meal plans) and Phase 6 (meal plans in Firestore) of
/// docs/user-data-architecture.md.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  final today = DateTime.now();
  final todayKey = MealPlanDocument.idFor(today);

  group('account switch during an operation', () {
    late InMemoryAuthRepository auth;
    late InMemoryKeyValueStore store;
    late _HeldMealsRepository meals;

    setUp(() async {
      auth = InMemoryAuthRepository();
      store = InMemoryKeyValueStore();
      meals = _HeldMealsRepository();
      await _signIn(auth, 'a@test.com');
    });

    test('a meal added for A is never written for B', () async {
      final plans = InMemoryMealPlanRepository(
        recommendationsRepository: InMemoryRecommendationsRepository(),
        store: store,
        authRepository: auth,
        mealsRepository: meals,
      );
      addTearDown(plans.dispose);
      await plans.initialize();

      meals.holdNextRead();
      final add = plans.addMealToDate(today, _planned('extra'));
      await _settle();
      await _signIn(auth, 'b@test.com');
      meals.release();

      await expectLater(add, throwsA(isA<StateError>()));
      expect(await store.getString('meal_plans_v1_b@test.com'), isNull);
      expect(await store.getString('meal_plans_v1_a@test.com'), isNull);
    });

    test('an AI reply for A is never shown or stored for B; A keeps the '
        'question', () async {
      final ai = InMemoryAiAssistantRepository(
        store: store,
        authRepository: auth,
        mealsRepository: meals,
      );
      addTearDown(ai.dispose);
      await ai.initialize();

      meals.holdNextRead();
      final send = ai.sendMessage('What should I eat?');
      await _settle();
      await _signIn(auth, 'b@test.com');
      meals.release();

      await expectLater(send, throwsA(isA<StateError>()));
      expect(await ai.getHistory(), isEmpty, reason: "B's history");
      expect(await store.getString('ai_chat_v1_b@test.com'), isNull);
      final stored =
          jsonDecode((await store.getString('ai_chat_v1_a@test.com'))!)
              as List<dynamic>;
      expect(stored.map((m) => (m as Map)['text']), ['What should I eat?']);
    });
  });

  group('meal plans in Firestore', () {
    late InMemoryAuthRepository auth;
    late InMemoryKeyValueStore store;
    late _FakeMealPlans remote;
    late InMemoryMealPlanRepository plans;

    InMemoryMealPlanRepository build({Duration? timeout}) =>
        InMemoryMealPlanRepository(
          recommendationsRepository: InMemoryRecommendationsRepository(),
          store: store,
          authRepository: auth,
          remote: remote,
          firstSnapshotTimeout: timeout ?? const Duration(seconds: 1),
        );

    setUp(() {
      auth = InMemoryAuthRepository();
      store = InMemoryKeyValueStore();
      remote = _FakeMealPlans();
      plans = build();
    });

    tearDown(() => plans.dispose());

    test('approving goes to the signed-in account, not the device', () async {
      await _signIn(auth, 'a@test.com');
      // A day nobody planned is empty; approve a generated draft instead.
      final draft = await plans.generateAiPlan(
        goal: 'Eat healthier',
        startDate: today,
        durationDays: 1,
        availableFoods: const [],
        mealPattern: '3 meals + 1 snack',
      );

      await plans.approvePlan(draft);

      expect(remote.writes, ['a@test.com $todayKey']);
      expect(remote.plansOf('a@test.com').keys, [todayKey]);
      expect(await store.getKeys(), isEmpty);
      expect(
        (await plans.getMealPlanForDate(today)).statusNote,
        contains('Approved'),
      );
    });

    test('each account sees only its own plans', () async {
      await _signIn(auth, 'a@test.com');
      await plans.approvePlan([await plans.getMealPlanForDate(today)]);

      await _signIn(auth, 'b@test.com');
      expect(
        (await plans.getMealPlanForDate(today)).statusNote,
        isNot(contains('Approved')),
      );
      expect(remote.plansOf('b@test.com'), isEmpty);
    });

    test('a plan approved on another device appears', () async {
      await _signIn(auth, 'a@test.com');
      await plans.initialize();
      var changes = 0;
      final sub = plans.changes.listen((_) => changes++);

      final other = _plan(today, statusNote: '2 planned meals · Approved');
      remote.otherDevice('a@test.com', other);
      await _settle();

      expect(changes, greaterThan(0));
      expect((await plans.getMealPlanForDate(today)).meals.map((m) => m.id), [
        'm1',
        'm2',
      ]);
      await sub.cancel();
    });

    test('the first plans after a slow start are applied', () async {
      remote.answerOnListen = false;
      final slow = build(timeout: const Duration(milliseconds: 20));
      addTearDown(slow.dispose);
      await _signIn(auth, 'a@test.com');
      await slow.initialize();

      remote.otherDevice('a@test.com', _plan(today));
      await _settle();

      expect((await slow.getMealPlanForDate(today)).meals.map((m) => m.id), [
        'm1',
        'm2',
      ]);
    });

    test('without an account plans stay in memory only', () async {
      await plans.approvePlan([await plans.getMealPlanForDate(today)]);

      expect(remote.writes, isEmpty);
      expect(await store.getKeys(), isEmpty);
    });
  });

  group('meal plan document', () {
    test('fields match firestore.rules; derived fields are not stored', () {
      final rules = File('firestore.rules').readAsStringSync();
      final start = rules.indexOf('function isMealPlan(');
      final match = RegExp(
        r'hasFields\(\w+,\s*\[([^\]]*)\],\s*\[([^\]]*)\]\)',
      ).firstMatch(rules.substring(start))!;
      Set<String> names(String list) => RegExp(
        r"'([A-Za-z]+)'",
      ).allMatches(list).map((m) => m.group(1)!).toSet();
      expect(names(match.group(2)!), MealPlanDocument.fields);

      final data = MealPlanDocument.toFirestore(
        _plan(today),
        serverTimestamp: 'server',
      );
      expect(data.keys.toSet(), MealPlanDocument.fields);
      expect(data[MealPlanDocument.dateField], todayKey);
      expect(MealPlanDocument.isValidId(todayKey), isTrue);
      expect(MealPlanDocument.isValidId('2026-12-1'), isFalse);
    });

    test('values are brought within the rules', () {
      final plan = _plan(
        today,
        meals: List.generate(15, (i) => _planned('m$i')),
        statusNote: 's' * 600,
      );
      final data = MealPlanDocument.toFirestore(
        plan,
        serverTimestamp: 'server',
      );
      expect(data['meals'], hasLength(MealPlanDocument.maxMeals));
      expect((data['statusNote']! as String).length, 500);
    });

    test('a stored plan reads back with its meals and nutrition', () {
      final plan = _plan(today);
      final data = MealPlanDocument.toFirestore(plan, serverTimestamp: 's');
      final stored = <Object?, Object?>{
        ...data,
        'nutrition': Map<Object?, Object?>.from(data['nutrition']! as Map),
        'meals': [
          for (final m in data['meals']! as List)
            Map<Object?, Object?>.from(m as Map),
        ],
      };

      final read = MealPlanDocument.fromFirestore(todayKey, stored);

      expect(MealPlanDocument.idFor(read.date), todayKey);
      expect(read.isToday, isTrue);
      expect(
        read.meals.map((m) => m.toJson()),
        plan.meals.map((m) => m.toJson()),
      );
      expect(read.nutrition.calories, plan.nutrition.calories);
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

PlannedMeal _planned(String id) => PlannedMeal(
  id: id,
  type: 'Lunch',
  time: '12:30 PM',
  title: 'Bowl $id',
  calories: 450,
  protein: '30g',
  carbs: '40g',
  fat: '12g',
  imageUrl: '',
  allergens: 'No declared allergens',
  tileColorHex: 0xFFE1E8D6,
);

DailyMealPlan _plan(
  DateTime date, {
  List<PlannedMeal>? meals,
  String statusNote = '2 planned meals',
}) {
  final planMeals = meals ?? [_planned('m1'), _planned('m2')];
  return DailyMealPlan.fromJson({
    'date': DateTime(date.year, date.month, date.day).toIso8601String(),
    'formattedDate': '',
    'meals': planMeals.map((m) => m.toJson()).toList(),
    'nutrition': {
      'calories': 900,
      'targetCalories': 2000,
      'proteinGrams': 60,
      'targetProteinGrams': 120,
      'carbsGrams': 80,
      'targetCarbsGrams': 220,
      'fatGrams': 24,
      'targetFatGrams': 60,
    },
    'statusNote': statusNote,
  });
}

/// Meals repository whose next day read waits until released.
class _HeldMealsRepository extends InMemoryMealsRepository {
  _HeldMealsRepository() : super(seedDefaultIfEmpty: false);

  Completer<void>? _next;
  Completer<void>? _held;

  void holdNextRead() => _next = Completer<void>();
  void release() => _held?.complete();

  @override
  Future<List<LoggedMeal>> getMealsForDate(DateTime date) async {
    final hold = _next;
    _next = null;
    if (hold != null) {
      _held = hold;
      await hold.future;
    }
    return super.getMealsForDate(date);
  }
}

/// Firestore-like meal plans: per-account day documents, live listeners.
class _FakeMealPlans implements MealPlansRemoteDataSource {
  final Map<String, Map<String, DailyMealPlan>> _plans = {};
  final Map<String, List<StreamController<Map<String, DailyMealPlan>>>>
  _listeners = {};
  final List<String> writes = [];

  /// When false, a new listener gets nothing until the next change.
  bool answerOnListen = true;

  Map<String, DailyMealPlan> plansOf(String uid) => Map.of(_plans[uid] ?? {});

  void otherDevice(String uid, DailyMealPlan plan) {
    (_plans[uid] ??= {})[MealPlanDocument.idFor(plan.date)] = plan;
    _emit(uid);
  }

  void _emit(String uid) {
    final listeners = _listeners[uid];
    if (listeners == null) return;
    for (final listener in List.of(listeners)) {
      if (!listener.isClosed) listener.add(plansOf(uid));
    }
  }

  @override
  Stream<Map<String, DailyMealPlan>> watchPlans(String uid) {
    late final StreamController<Map<String, DailyMealPlan>> controller;
    controller = StreamController<Map<String, DailyMealPlan>>(
      onListen: () {
        if (answerOnListen) controller.add(plansOf(uid));
      },
      onCancel: () => _listeners[uid]?.remove(controller),
    );
    _listeners.putIfAbsent(uid, () => []).add(controller);
    return controller.stream;
  }

  @override
  Future<void> savePlans(String uid, List<DailyMealPlan> plans) async {
    for (final plan in plans) {
      final id = MealPlanDocument.idFor(plan.date);
      writes.add('$uid $id');
      (_plans[uid] ??= {})[id] = plan;
    }
    _emit(uid);
  }
}
