import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/account_local_data.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/entities/auth_exception.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/entities/reauth_method.dart';
import 'package:nutrivision_capstone_project/features/meals/data/repositories/in_memory_meals_repository.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/logged_meal.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_nutrition.dart';
import 'package:nutrivision_capstone_project/features/profile/data/datasources/account_data_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/delete_account.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/account_data_remote_fake.dart';

/// Phase 7 (part A) of docs/user-data-architecture.md: client-side account
/// deletion and the full export, without the UI (part B).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('DeleteAccount', () {
    late InMemoryAuthRepository auth;
    late InMemoryKeyValueStore store;
    late FakeAccountDataRemote remote;
    late InMemoryProfileRepository profile;
    late DeleteAccount deleteAccount;

    setUp(() async {
      auth = InMemoryAuthRepository();
      store = InMemoryKeyValueStore();
      remote = FakeAccountDataRemote();
      profile = InMemoryProfileRepository(
        store: store,
        authRepository: auth,
        accountDataRemote: remote,
      );
      deleteAccount = DeleteAccount(
        authRepository: auth,
        profileRepository: profile,
      );
      await auth.signUp(
        name: 'Maya',
        email: 'maya@test.com',
        password: 'Password1',
      );
      for (final key in [
        'u:maya@test.com:logged_meals_v1',
        'u:maya@test.com:onboarding_profile_v1',
        'ai_chat_v1_maya@test.com',
        'meal_plans_v1_maya@test.com',
        // Not Maya's: kept.
        'u:other@test.com:logged_meals_v1',
        'ai_chat_v1_other@test.com',
        'auth.seen_welcome',
        'device.push_permission_status',
      ]) {
        await store.setString(key, '[]');
      }
    });

    tearDown(() => profile.dispose());

    test(
      'deletes the cloud data, this device\'s data, then the account',
      () async {
        await deleteAccount(password: 'Password1');

        expect(remote.deleted, ['maya@test.com']);
        expect(await store.getKeys(), {
          'u:other@test.com:logged_meals_v1',
          'ai_chat_v1_other@test.com',
          'auth.seen_welcome',
          'device.push_permission_status',
        });
        expect(auth.currentUser, isNull);
        expect(await profile.pendingAccountDeletion(), isNull);
      },
    );

    test('a wrong password deletes nothing', () async {
      await expectLater(
        deleteAccount(password: 'wrong'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.invalidCredentials,
          ),
        ),
      );

      expect(remote.deleted, isEmpty);
      expect(await store.getKeys(), contains('ai_chat_v1_maya@test.com'));
      expect(auth.currentUser?.email, 'maya@test.com');
    });

    test(
      'offline: the account is kept and the deletion can be retried',
      () async {
        remote.failDeletes = true;

        await expectLater(
          deleteAccount(password: 'Password1'),
          throwsA(isA<StateError>()),
        );
        expect(auth.currentUser?.email, 'maya@test.com');
        expect(await profile.pendingAccountDeletion(), 'maya@test.com');
        expect(await store.getKeys(), contains('ai_chat_v1_maya@test.com'));

        remote.failDeletes = false;
        await deleteAccount(password: 'Password1');

        expect(auth.currentUser, isNull);
        expect(await profile.pendingAccountDeletion(), isNull);
      },
    );

    test('a password account confirms with its password', () {
      expect(auth.reauthMethod, ReauthMethod.password);
    });
  });

  group('clearing logs', () {
    late InMemoryAuthRepository auth;
    late FakeAccountDataRemote remote;
    late InMemoryMealsRepository meals;
    late InMemoryProfileRepository profile;

    setUp(() {
      auth = InMemoryAuthRepository();
      remote = FakeAccountDataRemote();
      meals = InMemoryMealsRepository(
        initialMeals: [_meal('recent', DateTime.now())],
      );
      profile = InMemoryProfileRepository(
        store: InMemoryKeyValueStore(),
        authRepository: auth,
        mealsRepository: meals,
        accountDataRemote: remote,
      );
    });

    tearDown(() {
      profile.dispose();
      meals.dispose();
    });

    test('a signed-in account clears every meal and water day in the cloud, '
        'not only the recent ones', () async {
      await auth.signUp(
        name: 'Maya',
        email: 'maya@test.com',
        password: 'Password1',
      );

      await profile.clearAllUserLogs();

      expect(remote.clearedLogs, ['maya@test.com']);
      expect(FirestoreAccountDataRemoteDataSource.logSubcollections, [
        'mealLogs',
        'waterDays',
      ]);
    });

    test('offline nothing is reported as cleared', () async {
      await auth.signUp(
        name: 'Maya',
        email: 'maya@test.com',
        password: 'Password1',
      );
      remote.failDeletes = true;

      await expectLater(profile.clearAllUserLogs(), throwsA(isA<StateError>()));
      expect(remote.clearedLogs, isEmpty);
    });

    test('without an account the meals on this device are deleted', () async {
      await profile.clearAllUserLogs();

      expect(remote.clearedLogs, isEmpty);
      expect(await meals.getRecentMeals(), isEmpty);
    });
  });

  group('export', () {
    test('includes the cloud data and the device-only AI chat', () async {
      final auth = InMemoryAuthRepository();
      final store = InMemoryKeyValueStore();
      final remote = FakeAccountDataRemote()
        ..export = {
          'profile': {'uid': 'maya@test.com'},
          'mealLogs': [
            {'id': 'meal-1'},
          ],
        };
      final profile = InMemoryProfileRepository(
        store: store,
        authRepository: auth,
        accountDataRemote: remote,
      );
      addTearDown(profile.dispose);
      await auth.signUp(
        name: 'Maya',
        email: 'maya@test.com',
        password: 'Password1',
      );
      await store.setString(
        'ai_chat_v1_maya@test.com',
        jsonEncode([
          {'text': 'hi'},
        ]),
      );

      final export = await profile.exportUserData();

      expect(export['cloudData'], remote.export);
      expect(export['aiChat'], [
        {'text': 'hi'},
      ]);
      // The device-only summary is still there.
      expect(export['user'], isNotNull);
      expect(export.containsKey('loggedMeals'), isTrue);
    });
  });

  group('account data lists', () {
    test('device keys of one account', () {
      for (final key in [
        'u:uid-1:logged_meals_v1',
        'u:uid-1:water_tracker_goal_ml',
        'ai_chat_v1_uid-1',
        'meal_plans_v1_uid-1',
        'profile_settings_v1_uid-1',
        'favorite_foods_v1_uid-1',
      ]) {
        expect(AccountLocalData.belongsTo(key, 'uid-1'), isTrue, reason: key);
      }
      for (final key in [
        'u:uid-10:logged_meals_v1',
        'ai_chat_v1_uid-10',
        'u:guest:logged_meals_v1',
        'auth.seen_welcome',
        'auth.pending_profile_sync_v1',
        'device.push_permission_status',
        'migrations.legacy_account_cleanup_v1',
        'account.pending_deletion_uid',
      ]) {
        expect(AccountLocalData.belongsTo(key, 'uid-1'), isFalse, reason: key);
      }
      expect(AccountLocalData.belongsTo('u::x', ''), isFalse);
    });

    test('deleted subcollections are exactly the ones the rules allow', () {
      final rules = File('firestore.rules').readAsStringSync();
      final usersBlock = rules.substring(
        rules.indexOf('match /users/{userId}'),
        rules.indexOf('// Everything else is closed by default.'),
      );
      final inRules = RegExp(r'match /(\w+)/\{')
          .allMatches(usersBlock)
          .map((m) => m.group(1)!)
          .where((name) => name != 'users')
          .toSet();
      expect(
        FirestoreAccountDataRemoteDataSource.subcollections.toSet(),
        inRules,
      );
      // Every subcollection allows the owner to delete.
      expect(
        RegExp(r'allow delete: if isOwner\(\);').allMatches(usersBlock).length,
        inRules.length + 1, // + users/{uid} itself
      );
    });
  });
}

LoggedMeal _meal(String id, DateTime loggedAt) => LoggedMeal(
  id: id,
  name: 'Lunch bowl',
  category: 'Lunch',
  timeLabel: 'Today',
  servingLabel: '1 item',
  imageUrl: '',
  nutrition: const MealNutrition(
    calories: 520,
    protein: '40 g',
    carbs: '42 g',
    fat: '14 g',
  ),
  foods: const [],
  loggedAt: loggedAt,
);
