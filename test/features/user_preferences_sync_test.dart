import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/repositories/auth_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/models/onboarding_preferences_section.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/nutrition_targets.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/usecases/complete_onboarding.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/usecases/save_onboarding_draft.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/bloc/onboarding_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/data/models/settings_preferences_section.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/entities/profile_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/preferences_remote_fakes.dart';

/// Phase 4 of docs/user-data-architecture.md: onboarding and settings are
/// one Firestore document per account (`preferences/current`), each feature
/// writing its own section; the device-only notification permission stays
/// local; an unknown profile (new device, offline) is never read as "not
/// onboarded".
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  const done = OnboardingProfile(goal: 'Eat healthier', isCompleted: true);

  group('onboarding profile in Firestore', () {
    late InMemoryAuthRepository auth;
    late InMemoryKeyValueStore store;
    late FakeOnboardingRemote remote;
    late InMemoryOnboardingRepository onboarding;

    InMemoryOnboardingRepository build({
      Duration timeout = const Duration(milliseconds: 50),
    }) => InMemoryOnboardingRepository(
      store: store,
      authRepository: auth,
      remote: remote,
      firstSnapshotTimeout: timeout,
    );

    setUp(() {
      auth = InMemoryAuthRepository();
      store = InMemoryKeyValueStore();
      remote = FakeOnboardingRemote();
      onboarding = build();
    });

    tearDown(() => onboarding.dispose());

    test('saving goes to the signed-in account, not the device', () async {
      await _signIn(auth, 'a@test.com');
      await onboarding.initialize();

      await onboarding.saveDraft(const OnboardingProfile(goal: 'Lose weight'));
      await onboarding.complete(onboarding.draft);

      expect(remote.writes, ['a@test.com', 'a@test.com']);
      expect(
        OnboardingPreferencesSection.fromFirestore(
          remote.serverSection('a@test.com'),
        ).isCompleted,
        isTrue,
      );
      expect(await store.getKeys(), isEmpty);
    });

    test('a profile saved on another device opens as finished', () async {
      remote.seedServer('a@test.com', done);
      await _signIn(auth, 'a@test.com');

      await onboarding.initialize();

      expect(onboarding.isProfileAvailable, isTrue);
      expect(onboarding.draft.isCompleted, isTrue);
      expect(onboarding.draft.goal, 'Eat healthier');
    });

    test(
      'a new account (no profile on the server) starts onboarding',
      () async {
        await _signIn(auth, 'new@test.com');

        await onboarding.initialize();

        expect(onboarding.isProfileAvailable, isTrue);
        expect(onboarding.draft.isCompleted, isFalse);
      },
    );

    test('offline with an empty cache the profile is unavailable, not '
        '"not onboarded", until the server answers', () async {
      remote
        ..online = false
        ..seedServer('a@test.com', done);
      await _signIn(auth, 'a@test.com');

      await onboarding.initialize();
      expect(onboarding.isProfileAvailable, isFalse);
      expect(remote.writes, isEmpty, reason: 'nothing overwrites the server');

      final synced = onboarding.profileChanges.first;
      remote.goOnline();
      expect((await synced).isCompleted, isTrue);
      expect(onboarding.isProfileAvailable, isTrue);
    });

    test('each account sees only its own profile', () async {
      remote.seedServer('a@test.com', done);
      await _signIn(auth, 'a@test.com');
      await onboarding.initialize();
      expect(onboarding.draft.goal, 'Eat healthier');

      await _signIn(auth, 'b@test.com');
      await onboarding.initialize();
      expect(onboarding.draft.goal, isNull);
      await onboarding.saveDraft(const OnboardingProfile(goal: 'Gain muscle'));

      expect(
        OnboardingPreferencesSection.fromFirestore(
          remote.serverSection('a@test.com'),
        ).goal,
        'Eat healthier',
      );
      await _signIn(auth, 'a@test.com');
      await onboarding.initialize();
      expect(onboarding.draft.goal, 'Eat healthier');
    });

    test('an edit on another device reaches this one', () async {
      await _signIn(auth, 'a@test.com');
      await onboarding.initialize();

      final synced = onboarding.profileChanges.first;
      remote.otherDevice('a@test.com', done);

      expect((await synced).goal, 'Eat healthier');
    });

    test('this device\'s own write is not emitted twice', () async {
      await _signIn(auth, 'a@test.com');
      await onboarding.initialize();
      final emitted = <OnboardingProfile>[];
      final sub = onboarding.profileChanges.listen(emitted.add);

      await onboarding.saveDraft(const OnboardingProfile(goal: 'Lose weight'));
      await _settle();

      expect(emitted, hasLength(1));
      await sub.cancel();
    });

    test('without an account the profile stays in memory only', () async {
      await onboarding.initialize();
      await onboarding.saveDraft(const OnboardingProfile(goal: 'Lose weight'));

      expect(onboarding.draft.goal, 'Lose weight');
      expect(remote.writes, isEmpty);
      expect(await store.getKeys(), isEmpty);
    });

    test('OnboardingBloc reports an unavailable profile', () async {
      remote
        ..online = false
        ..seedServer('a@test.com', done);
      await _signIn(auth, 'a@test.com');
      final bloc = OnboardingBloc(
        initialProfile: onboarding.draft,
        saveDraft: SaveOnboardingDraft(onboarding),
        complete: CompleteOnboarding(onboarding),
        repository: onboarding,
      );

      bloc.add(const OnboardingStatusRequested());
      final checked = await bloc.stream.firstWhere((s) => s.statusChecks > 0);

      expect(checked.profileUnavailable, isTrue);
      expect(checked.profile.isCompleted, isFalse);
      await bloc.close();
    });
  });

  group('onboarding section limits', () {
    test('values are brought within the rules before writing', () {
      final section = OnboardingPreferencesSection.toFirestore(
        OnboardingProfile(
          goal: 'g' * 150,
          age: 200,
          heightCm: 0,
          weightKg: 70.5,
          allergies: {for (var i = 0; i < 60; i++) 'allergy $i', 'x' * 101},
          customTargets: const NutritionTargets(
            calories: 50000,
            proteinGrams: -5,
            carbsGrams: 200,
            fatGrams: 60,
            waterMl: 2500,
          ),
        ),
      );

      expect((section['goal']! as String).length, 100);
      expect(section['age'], isNull);
      expect(section['heightCm'], isNull);
      expect(section['weightKg'], 70.5);
      final allergies = section['allergies']! as List<String>;
      expect(allergies, hasLength(50));
      expect(allergies.every((a) => a.length <= 100), isTrue);
      final targets = section['customTargets']! as Map<String, Object>;
      expect(targets['calories'], 20000);
      expect(targets['proteinGrams'], 0);
    });

    test('a stored section reads back as the same profile', () {
      const profile = OnboardingProfile(
        goal: 'Eat healthier',
        age: 29,
        heightCm: 170,
        weightKg: 68.5,
        allergies: {'Peanuts'},
        customTargets: NutritionTargets(
          calories: 1900,
          proteinGrams: 110,
          carbsGrams: 210,
          fatGrams: 60,
          waterMl: 2500,
        ),
        isCompleted: true,
      );
      // Firestore returns untyped maps.
      final stored = Map<Object?, Object?>.from(
        OnboardingPreferencesSection.toFirestore(profile).map(
          (k, v) => MapEntry(k, v is Map ? Map<Object?, Object?>.from(v) : v),
        ),
      );

      final read = OnboardingPreferencesSection.fromFirestore(stored);

      expect(read.toJson(), profile.toJson());
    });
  });

  group('settings in Firestore', () {
    late InMemoryAuthRepository auth;
    late InMemoryKeyValueStore store;
    late FakeSettingsRemote remote;
    late InMemoryProfileRepository profile;

    setUp(() {
      auth = InMemoryAuthRepository();
      store = InMemoryKeyValueStore();
      remote = FakeSettingsRemote();
      profile = InMemoryProfileRepository(
        store: store,
        authRepository: auth,
        settingsRemote: remote,
        firstSnapshotTimeout: const Duration(milliseconds: 50),
      );
    });

    tearDown(() => profile.dispose());

    test(
      'settings sync; the notification permission stays on the device',
      () async {
        await _signIn(auth, 'a@test.com');

        await profile.saveSettings(
          const ProfileSettings(
            mealReminders: false,
            reminderHour: 7,
            pushPermissionStatus: 'granted',
          ),
        );

        final section = remote.sectionOf('a@test.com')! as Map;
        expect(section['mealReminders'], isFalse);
        expect(section['reminderHour'], 7);
        expect(section.containsKey('pushPermissionStatus'), isFalse);
        expect(
          await store.getString(SettingsPreferencesSection.pushPermissionKey),
          'granted',
        );
        expect(await store.getKeys(), {
          SettingsPreferencesSection.pushPermissionKey,
        });
      },
    );

    test('each account has its own settings; the device permission is '
        'shared', () async {
      await _signIn(auth, 'a@test.com');
      await profile.saveSettings(
        const ProfileSettings(reminderHour: 7, pushPermissionStatus: 'granted'),
      );

      await _signIn(auth, 'b@test.com');
      final b = await profile.getSettings();
      expect(b.reminderHour, const ProfileSettings().reminderHour);
      expect(b.pushPermissionStatus, 'granted');

      await _signIn(auth, 'a@test.com');
      expect((await profile.getSettings()).reminderHour, 7);
    });

    test('an edit on another device reaches this one', () async {
      await _signIn(auth, 'a@test.com');
      await profile.initialize();

      final changed = profile.changes.first;
      remote.otherDevice(
        'a@test.com',
        const ProfileSettings(weeklyInsights: false),
      );

      expect((await changed).weeklyInsights, isFalse);
    });

    test('without an account settings stay in memory only', () async {
      await profile.saveSettings(const ProfileSettings(reminderHour: 6));

      expect((await profile.getSettings()).reminderHour, 6);
      expect(remote.writes, isEmpty);
    });

    test('settings values are brought within the rules', () {
      final section = SettingsPreferencesSection.toFirestore(
        ProfileSettings(
          reminderHour: 30,
          reminderMinute: -1,
          quietHoursLabel: 'q' * 150,
        ),
      );
      expect(section['reminderHour'], 23);
      expect(section['reminderMinute'], 0);
      expect((section['quietHoursLabel']! as String).length, 100);
    });
  });

  group('sections match firestore.rules', () {
    test('onboarding fields', () {
      final rule = _functionFields('isOnboarding');
      expect(rule.allowed, OnboardingPreferencesSection.fields);
      expect(
        OnboardingPreferencesSection.toFirestore(
          const OnboardingProfile(),
        ).keys.toSet(),
        OnboardingPreferencesSection.fields,
      );
      expect(
        OnboardingPreferencesSection.fields.containsAll(rule.required),
        isTrue,
      );
    });

    test('settings fields', () {
      final rule = _functionFields('isSettings');
      expect(rule.allowed, SettingsPreferencesSection.fields);
      expect(
        SettingsPreferencesSection.toFirestore(
          const ProfileSettings(),
        ).keys.toSet(),
        SettingsPreferencesSection.fields,
      );
      expect(rule.allowed, isNot(contains('pushPermissionStatus')));
    });

    test('document metadata', () {
      final rule = _functionFields('isPreferences');
      expect(rule.allowed, {
        OnboardingPreferencesSection.schemaVersionField,
        OnboardingPreferencesSection.field,
        SettingsPreferencesSection.field,
        OnboardingPreferencesSection.updatedAtField,
      });
      expect(OnboardingPreferencesSection.schemaVersion, 1);
      expect(SettingsPreferencesSection.schemaVersion, 1);
      expect(
        OnboardingPreferencesSection.collection,
        SettingsPreferencesSection.collection,
      );
      expect(
        OnboardingPreferencesSection.documentId,
        SettingsPreferencesSection.documentId,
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
