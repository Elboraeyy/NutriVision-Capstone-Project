import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/core/storage/legacy_account_data_cleanup.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/auth/data/datasources/firebase_auth_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/auth/data/datasources/user_profile_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/auth/data/mappers/firebase_auth_error_mapper.dart';
import 'package:nutrivision_capstone_project/features/auth/data/models/auth_account_model.dart';
import 'package:nutrivision_capstone_project/features/auth/data/models/user_profile_document.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/firebase_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/user_profile_sync.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/entities/auth_exception.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/entities/auth_user.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/entities/reauth_method.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_in.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_out.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/usecases/sign_up.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/entities/auth_limits.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_toast.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/bloc/auth_session_bloc.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/utils/auth_navigation.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/utils/auth_validation.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/screens/sign_up_screen.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/widgets/sign_up_widgets.dart';
import 'package:nutrivision_capstone_project/features/auth/presentation/widgets/google_sign_in_button.dart';
import 'package:nutrivision_capstone_project/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/datasources/onboarding_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/onboarding/presentation/screens/goal_screen.dart';
import 'package:nutrivision_capstone_project/features/welcome/presentation/screens/welcome_screen.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/delete_account.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/widgets/sign_out_dialog.dart';
import 'package:nutrivision_capstone_project/main.dart';

import 'fakes/account_data_remote_fake.dart';
import 'fakes/preferences_remote_fakes.dart';

// Firebase Authentication + Firestore user profiles, with hand-written fakes
// (no Firebase project or credentials needed).
// Plan: agents/tests/features/firebase_auth.md.

/// Behaves like Firebase Auth: [accountChanges] emits the current account
/// first, then every change.
class FakeAuthDataSource implements FirebaseAuthRemoteDataSource {
  FakeAuthDataSource({this.current});

  AuthAccountModel? current;
  final _changes = StreamController<AuthAccountModel?>.broadcast();
  final Map<String, (String, AuthAccountModel)> _accounts = {};
  GoogleSignInOutcome? googleOutcome;
  AuthException? googleError;
  AuthException? resetError;
  int googleCalls = 0;
  int deletedAccounts = 0;
  int signOuts = 0;
  final List<String> resetEmails = [];

  /// Holds email sign-in open until completed, to observe the loading state.
  Completer<void>? signInGate;

  /// Thrown by [signOut], when set.
  AuthException? signOutError;

  void emit(AuthAccountModel? account) {
    current = account;
    _changes.add(account);
  }

  @override
  AuthAccountModel? get currentAccount => current;

  /// Delays the restored session, like a slow Firebase start.
  Duration? restoreDelay;

  @override
  Stream<AuthAccountModel?> accountChanges() async* {
    final delay = restoreDelay;
    if (delay != null) await Future<void>.delayed(delay);
    yield current;
    yield* _changes.stream;
  }

  @override
  Future<AuthAccountModel> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    if (_accounts.containsKey(email)) {
      throw FirebaseAuthErrorMapper.fromFirebaseCode('email-already-in-use');
    }
    final account = AuthAccountModel(
      uid: 'uid-${_accounts.length + 1}',
      email: email,
    );
    _accounts[email] = (password, account.copyWith(displayName: name));
    // Firebase reports the new user before the display name is set.
    emit(account);
    return account.copyWith(displayName: name);
  }

  @override
  Future<AuthAccountModel> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final gate = signInGate;
    if (gate != null) await gate.future;
    final entry = _accounts[email];
    if (entry == null || entry.$1 != password) {
      throw FirebaseAuthErrorMapper.fromFirebaseCode('invalid-credential');
    }
    emit(entry.$2);
    return entry.$2;
  }

  @override
  Future<GoogleSignInOutcome> signInWithGoogle() async {
    googleCalls++;
    final error = googleError;
    if (error != null) throw error;
    final outcome = googleOutcome!;
    emit(outcome.account);
    return outcome;
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    final error = resetError;
    if (error != null) throw error;
    resetEmails.add(email);
  }

  /// Thrown by [deleteCurrentAccount], when set (for example
  /// `requires-recent-login`).
  AuthException? deleteError;

  @override
  Future<void> deleteCurrentAccount() async {
    final error = deleteError;
    if (error != null) throw error;
    deletedAccounts++;
  }

  /// Provider ids of the signed-in account.
  List<String> providerIds = const ['password'];
  final List<String> reauths = [];

  /// Thrown by the next re-authentication, when set.
  AuthException? reauthError;

  @override
  List<String> get currentProviderIds =>
      current == null ? const [] : providerIds;

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    final error = reauthError;
    if (error != null) throw error;
    final entry = _accounts[current?.email];
    if (entry != null && entry.$1 != password) {
      throw FirebaseAuthErrorMapper.fromFirebaseCode('wrong-password');
    }
    reauths.add('password');
  }

  @override
  Future<void> reauthenticateWithGoogle() async {
    final error = reauthError;
    if (error != null) throw error;
    reauths.add('google');
  }

  /// Thrown by the next server checks of the session, when set.
  AuthException? reloadError;
  int reloads = 0;

  @override
  Future<void> updateDisplayName(String name) async {
    final account = current;
    if (account == null) throw const AuthException('Signed out.');
    current = account.copyWith(displayName: name);
  }

  @override
  Future<void> reloadCurrentAccount() async {
    reloads++;
    final error = reloadError;
    if (error != null) throw error;
  }

  @override
  Future<void> signOut() async {
    final error = signOutError;
    if (error != null) throw error;
    signOuts++;
    emit(null);
  }

  /// The token [getIdToken] returns while signed in.
  String? idToken = 'test-token';

  @override
  Future<String?> getIdToken() async => current == null ? null : idToken;
}

class FakeProfileDataSource implements UserProfileRemoteDataSource {
  final List<UserProfileDocument> upserts = [];
  Object? error;
  Completer<void>? gate;
  int attempts = 0;

  /// Errors thrown by the next attempts, in order, before [error] applies.
  final List<Object> failNext = [];

  @override
  Future<void> upsertProfile(UserProfileDocument profile) async {
    attempts++;
    if (failNext.isNotEmpty) throw failNext.removeAt(0);
    final wait = gate;
    if (wait != null) await wait.future;
    final failure = error;
    if (failure != null) throw failure;
    upserts.add(profile);
  }

  /// Whether `users/{uid}` records terms acceptance (returning accounts).
  bool termsRecorded = true;

  /// Thrown by the terms check, when set.
  Object? termsError;

  /// Holds the terms check open until completed (a slow Firestore read).
  Completer<void>? termsGate;
  int termsChecks = 0;

  @override
  Future<void> updateFullName(String uid, String name) async {
    fullNames[uid] = name;
  }

  final fullNames = <String, String>{};

  @override
  Future<bool> hasAcceptedTerms(String uid) async {
    termsChecks++;
    final wait = termsGate;
    if (wait != null) await wait.future;
    final failure = termsError;
    if (failure != null) throw failure;
    return termsRecorded;
  }
}

const _googleAccount = AuthAccountModel(
  uid: 'google-uid',
  displayName: 'Maya Lee',
  email: 'maya@gmail.com',
  photoUrl: 'https://example.invalid/maya.png',
);

const _newGoogle = GoogleSignInOutcome(
  account: _googleAccount,
  isNewUser: true,
);

const _returningGoogle = GoogleSignInOutcome(
  account: _googleAccount,
  isNewUser: false,
);

typedef _Setup = ({
  FirebaseAuthRepository repository,
  FakeAuthDataSource auth,
  FakeProfileDataSource profiles,
  LocalKeyValueStore store,
});

_Setup _setUp({
  AuthAccountModel? signedIn,
  LocalKeyValueStore? store,
  FakeAuthDataSource? auth,
  FakeProfileDataSource? profiles,
  Duration restoreTimeout = const Duration(milliseconds: 200),
  Duration revalidateInterval = const Duration(minutes: 5),
  DateTime Function()? clock,
  Future<void> Function()? waitForPendingWrites,
}) {
  final fakeAuth = auth ?? FakeAuthDataSource(current: signedIn);
  final fakeProfiles = profiles ?? FakeProfileDataSource();
  final localStore = store ?? InMemoryKeyValueStore();
  final repository = FirebaseAuthRepository(
    authDataSource: fakeAuth,
    profileDataSource: fakeProfiles,
    store: localStore,
    restoreTimeout: restoreTimeout,
    revalidateInterval: revalidateInterval,
    clock: clock,
    profileWriteTimeout: const Duration(milliseconds: 200),
    // Fail fast in tests; production retries with backoff.
    profileRetryDelays: const [],
    waitForPendingWrites: waitForPendingWrites,
    pendingWritesTimeout: const Duration(milliseconds: 100),
  );
  return (
    repository: repository,
    auth: fakeAuth,
    profiles: fakeProfiles,
    store: localStore,
  );
}

AuthSessionBloc _bloc(FirebaseAuthRepository repository) => AuthSessionBloc(
  repository: repository,
  signIn: SignIn(repository),
  signUp: SignUp(repository),
  signOut: SignOut(repository),
);

Future<void> _signUpMaya(FirebaseAuthRepository repository) => repository
    .signUp(name: 'Maya', email: 'maya@example.com', password: 'Password1');

void main() {
  group('FirebaseAuthRepository: session', () {
    test('restores a saved Firebase session and scopes data by UID', () async {
      final s = _setUp(
        signedIn: const AuthAccountModel(
          uid: 'uid-9',
          displayName: 'Maya',
          email: 'maya@example.com',
        ),
      );
      final emitted = s.repository.userChanges.first;
      await s.repository.initialize();

      expect((await emitted)?.id, 'uid-9');
      expect(s.repository.currentUser?.name, 'Maya');
      expect(s.repository.currentScopeId, 'uid-9');
      s.repository.dispose();
    });

    test('a signed-out device restores to guest', () async {
      final s = _setUp();
      await s.repository.initialize();
      expect(s.repository.currentUser, isNull);
      expect(s.repository.currentScopeId, 'guest');
      expect(s.repository.hasSeenWelcome, isFalse);
      s.repository.dispose();
    });

    test('sign out and an outside sign-out both clear the session', () async {
      final s = _setUp();
      s.auth.googleOutcome = _returningGoogle;
      await s.repository.initialize();
      await s.repository.signInWithGoogle();

      await s.repository.signOut();
      expect(s.repository.currentUser, isNull);
      expect(s.repository.currentScopeId, 'guest');
      expect(s.auth.signOuts, 1);

      await s.repository.signInWithGoogle();
      final cleared = s.repository.userChanges.firstWhere((u) => u == null);
      s.auth.emit(null); // For example, the account was disabled.
      await cleared;
      expect(s.repository.currentUser, isNull);
      s.repository.dispose();
    });
  });

  group('FirebaseAuthRepository: email', () {
    test('sign up keeps the name, scopes by UID, and writes users/{uid} '
        'with the accepted terms', () async {
      final s = _setUp();
      await s.repository.initialize();
      final changes = <AuthUser?>[];
      final sub = s.repository.userChanges.listen(changes.add);

      await _signUpMaya(s.repository);
      await s.repository.profileSyncIdle;

      expect(s.repository.currentUser?.name, 'Maya');
      expect(s.repository.currentScopeId, 'uid-1');
      // One session change, even though Firebase also reported the user.
      expect(changes.map((u) => u?.id), ['uid-1']);
      final doc = s.profiles.upserts.single;
      expect(doc.uid, 'uid-1');
      expect(doc.fullName, 'Maya');
      expect(doc.email, 'maya@example.com');
      expect(doc.termsAccepted, isTrue);
      expect(await s.store.getBool('auth.seen_welcome'), isTrue);
      await sub.cancel();
      s.repository.dispose();
    });

    // Owner request, 2026-12-04: the name can be changed from Profile.
    test('a changed name is saved to the account and users/{uid}, and '
        'reported', () async {
      final s = _setUp();
      await s.repository.initialize();
      await _signUpMaya(s.repository);
      await s.repository.profileSyncIdle;
      final changes = <AuthUser?>[];
      final sub = s.repository.userChanges.listen(changes.add);

      final user = await s.repository.updateName('Maya Hassan');
      await pumpEventQueue();

      expect(user.name, 'Maya Hassan');
      expect(s.repository.currentUser?.name, 'Maya Hassan');
      expect(s.auth.current?.displayName, 'Maya Hassan');
      expect(s.profiles.fullNames['uid-1'], 'Maya Hassan');
      expect(changes.map((u) => u?.name), ['Maya Hassan']);
      await sub.cancel();
      s.repository.dispose();
    });

    test('sign in shows a clear error for wrong credentials', () async {
      final s = _setUp();
      await s.repository.initialize();
      await _signUpMaya(s.repository);
      await s.repository.signOut();

      await expectLater(
        s.repository.signIn(email: 'maya@example.com', password: 'nope'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.code, 'code', AuthErrorCode.invalidCredentials)
              .having(
                (e) => e.message,
                'message',
                'Incorrect email or password.',
              ),
        ),
      );
      final user = await s.repository.signIn(
        email: 'maya@example.com',
        password: 'Password1',
      );
      expect(user.name, 'Maya');
      s.repository.dispose();
    });

    test('signing in never waits for Firestore', () async {
      final s = _setUp();
      s.profiles.gate = Completer<void>(); // Firestore hangs.
      await s.repository.initialize();

      await _signUpMaya(s.repository).timeout(const Duration(seconds: 1));
      expect(s.repository.currentUser?.id, 'uid-1');
      expect(s.profiles.upserts, isEmpty);

      s.profiles.gate!.complete();
      await s.repository.profileSyncIdle;
      expect(s.profiles.upserts.single.uid, 'uid-1');
      s.repository.dispose();
    });

    test(
      'a failed profile write is kept and written after a restart',
      () async {
        final store = InMemoryKeyValueStore();
        final first = _setUp(store: store);
        first.profiles.error = Exception('offline');
        await first.repository.initialize();
        await _signUpMaya(first.repository);
        await first.repository.profileSyncIdle;

        expect(first.repository.currentUser, isNotNull);
        expect(first.profiles.upserts, isEmpty);
        expect(await store.getString(UserProfileSync.pendingKey), isNotNull);
        first.repository.dispose();

        // App restart: Firebase restores the session, the queue is flushed.
        final second = _setUp(
          store: store,
          signedIn: const AuthAccountModel(
            uid: 'uid-1',
            email: 'maya@example.com',
          ),
        );
        await second.repository.initialize();
        await second.repository.profileSyncIdle;

        final doc = second.profiles.upserts.single;
        expect(doc.uid, 'uid-1');
        expect(doc.fullName, 'Maya');
        expect(doc.termsAccepted, isTrue);
        expect(await store.getString(UserProfileSync.pendingKey), isNull);
        second.repository.dispose();
      },
    );
  });

  group('FirebaseAuthRepository: Google', () {
    test('a returning user signs in without a terms step', () async {
      final s = _setUp();
      s.auth.googleOutcome = _returningGoogle;
      await s.repository.initialize();

      final result = await s.repository.signInWithGoogle();
      await s.repository.profileSyncIdle;
      expect(result.isNewUser, isFalse);
      expect(result.requiresTermsAcceptance, isFalse);
      expect(s.profiles.upserts.single.termsAccepted, isFalse);
      s.repository.dispose();
    });

    test(
      'a new user who accepted the terms on Sign Up registers at once',
      () async {
        final s = _setUp();
        s.auth.googleOutcome = _newGoogle;
        await s.repository.initialize();

        final result = await s.repository.signInWithGoogle(termsAccepted: true);
        await s.repository.profileSyncIdle;
        expect(result.isNewUser, isTrue);
        expect(result.requiresTermsAcceptance, isFalse);
        expect(result.user.photoUrl, 'https://example.invalid/maya.png');
        expect(s.profiles.upserts.single.termsAccepted, isTrue);
        s.repository.dispose();
      },
    );

    test('a new user from Sign In must accept the terms first', () async {
      final s = _setUp();
      s.auth.googleOutcome = _newGoogle;
      await s.repository.initialize();

      final result = await s.repository.signInWithGoogle();
      expect(result.requiresTermsAcceptance, isTrue);
      await s.repository.profileSyncIdle;
      expect(s.profiles.upserts, isEmpty, reason: 'no profile before consent');
      expect(
        await s.store.getString(FirebaseAuthRepository.pendingTermsKey),
        'google-uid',
      );

      final user = await s.repository.acceptTerms();
      await s.repository.profileSyncIdle;
      expect(user.id, 'google-uid');
      expect(s.profiles.upserts.single.termsAccepted, isTrue);
      expect(
        await s.store.getString(FirebaseAuthRepository.pendingTermsKey),
        isNull,
      );
      s.repository.dispose();
    });

    test('declining the terms removes the new account', () async {
      final s = _setUp();
      s.auth.googleOutcome = _newGoogle;
      await s.repository.initialize();
      await s.repository.signInWithGoogle();

      await s.repository.declineTerms();
      await s.repository.profileSyncIdle;
      expect(s.auth.deletedAccounts, 1);
      expect(s.auth.signOuts, 1);
      expect(s.repository.currentUser, isNull);
      expect(s.profiles.upserts, isEmpty);
      expect(
        await s.store.getString(FirebaseAuthRepository.pendingTermsKey),
        isNull,
      );
      s.repository.dispose();
    });

    test('closing the app during the terms step removes the account', () async {
      final store = InMemoryKeyValueStore();
      await store.setString(
        FirebaseAuthRepository.pendingTermsKey,
        'google-uid',
      );
      final s = _setUp(store: store, signedIn: _googleAccount);
      await s.repository.initialize();

      expect(s.repository.currentUser, isNull);
      expect(s.auth.deletedAccounts, 1);
      expect(
        await store.getString(FirebaseAuthRepository.pendingTermsKey),
        isNull,
      );
      s.repository.dispose();
    });

    test('a cancelled Google sign-in leaves the user signed out', () async {
      final s = _setUp();
      s.auth.googleError = FirebaseAuthErrorMapper.fromGoogleCode('canceled');
      await s.repository.initialize();
      await expectLater(
        s.repository.signInWithGoogle(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.cancelled,
          ),
        ),
      );
      expect(s.repository.currentUser, isNull);
      expect(s.profiles.upserts, isEmpty);
      s.repository.dispose();
    });
  });

  group('FirebaseAuthRepository: password reset', () {
    test('validates the email and sends a link', () async {
      final s = _setUp();
      await expectLater(
        s.repository.sendPasswordResetEmail(email: '  '),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.invalidEmail,
          ),
        ),
      );
      await s.repository.sendPasswordResetEmail(email: 'maya@example.com');
      expect(s.auth.resetEmails, ['maya@example.com']);
      s.repository.dispose();
    });

    test('an unknown email looks the same as a registered one', () async {
      final s = _setUp();
      s.auth.resetError = FirebaseAuthErrorMapper.fromFirebaseCode(
        'user-not-found',
      );
      await s.repository.sendPasswordResetEmail(email: 'nobody@example.com');
      s.repository.dispose();
    });

    test('network and format errors are still reported', () async {
      final s = _setUp();
      s.auth.resetError = FirebaseAuthErrorMapper.fromFirebaseCode(
        'network-request-failed',
      );
      await expectLater(
        s.repository.sendPasswordResetEmail(email: 'maya@example.com'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.network,
          ),
        ),
      );
      s.auth.resetError = FirebaseAuthErrorMapper.fromFirebaseCode(
        'invalid-email',
      );
      await expectLater(
        s.repository.sendPasswordResetEmail(email: 'maya@'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.invalidEmail,
          ),
        ),
      );
      s.repository.dispose();
    });
  });

  group('UserProfileDocument', () {
    const doc = UserProfileDocument(
      uid: 'u1',
      email: 'maya@example.com',
      fullName: 'Maya',
      photoUrl: 'https://example.invalid/p.png',
      termsAccepted: true,
    );

    test('a new document gets every initial field', () {
      final payload = doc.toWritePayload(existing: null, timestamp: 'TS');
      expect(payload, {
        'uid': 'u1',
        'email': 'maya@example.com',
        'fullName': 'Maya',
        'photoUrl': 'https://example.invalid/p.png',
        'createdAt': 'TS',
        'preferences': <String, dynamic>{},
        'termsAcceptedAt': 'TS',
        'updatedAt': 'TS',
      });
    });

    test(
      'an existing profile keeps its name, photo, dates, and preferences',
      () {
        final payload = doc.toWritePayload(
          existing: {
            'fullName': 'Maya (edited)',
            'photoUrl': 'https://example.invalid/custom.png',
            'createdAt': 'OLD',
            'termsAcceptedAt': 'OLD',
            'preferences': {'units': 'metric'},
          },
          timestamp: 'TS',
        );
        expect(payload, {
          'uid': 'u1',
          'email': 'maya@example.com',
          'updatedAt': 'TS',
        });
      },
    );

    test('missing values are filled in from the Google account', () {
      final payload = doc.toWritePayload(
        existing: {'fullName': '  ', 'createdAt': 'OLD', 'preferences': {}},
        timestamp: 'TS',
      );
      expect(payload['fullName'], 'Maya');
      expect(payload['photoUrl'], 'https://example.invalid/p.png');
      expect(payload.containsKey('createdAt'), isFalse);
      expect(payload.containsKey('preferences'), isFalse);
    });

    test('writes only allowed, correctly typed fields (mirrors the rules)', () {
      final payload = doc.toWritePayload(existing: null, timestamp: 'TS');
      expect(
        UserProfileDocument.allowedFields.containsAll(payload.keys),
        isTrue,
      );
      for (final key in ['uid', 'email', 'fullName', 'photoUrl']) {
        expect(payload[key], isA<String>(), reason: key);
      }
      expect(payload['preferences'], isA<Map<String, dynamic>>());
      expect(
        payload.keys.where((k) => k.toLowerCase().contains('password')),
        isEmpty,
      );
    });

    test('queued documents survive a save and merge without losing data', () {
      final restored = UserProfileDocument.fromJson(
        jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>,
      );
      expect(restored.fullName, 'Maya');
      expect(restored.termsAccepted, isTrue);
      final merged = restored.mergedWith(
        const UserProfileDocument(uid: 'u1', email: 'maya@example.com'),
      );
      expect(merged.fullName, 'Maya');
      expect(merged.termsAccepted, isTrue);
    });
  });

  test('firestore.rules allow exactly the fields the app writes', () {
    final rules = File('firestore.rules').readAsStringSync();
    final listed = RegExp(r"hasOnly\(\[([^\]]*)\]\)").firstMatch(rules)!;
    final fields = RegExp(
      r"'([a-zA-Z]+)'",
    ).allMatches(listed.group(1)!).map((m) => m.group(1)).toSet();
    expect(fields, UserProfileDocument.allowedFields);
    expect(rules, contains('request.auth.uid == userId'));
    expect(rules, contains('data.email == request.auth.token.email'));
    expect(rules, contains('allow list: if false;'));
    // Only the owner deletes users/{uid} (account deletion, Phase 7).
    final profileRule = rules.substring(
      rules.indexOf('match /users/{userId}'),
      rules.indexOf('// --- Shared validators'),
    );
    expect(profileRule, contains('allow delete: if isOwner();'));
    expect(rules, contains('match /{document=**}'));
  });

  group('Profile name length (rules: fullName.size() <= 100)', () {
    String validate(String name) =>
        AuthValidation.validateSignUp(
          name: name,
          email: 'maya@example.com',
          password: 'Password1',
          confirmPassword: 'Password1',
          termsAccepted: true,
        ) ??
        'ok';

    test('Sign Up accepts 100 characters and rejects 101 with a message', () {
      expect(AuthLimits.maxNameLength, 100);
      expect(validate('a' * 100), 'ok');
      expect(validate('  ${'a' * 100}  '), 'ok', reason: 'trimmed');
      expect(validate('a' * 101), AuthValidation.nameTooLongMessage);
      expect(
        AuthValidation.nameTooLongMessage,
        'Name must be 100 characters or fewer.',
      );
    });

    test('names that fit are stored unchanged', () {
      expect(UserProfileDocument.fitFullName('Maya Lee'), 'Maya Lee');
      expect(UserProfileDocument.fitFullName('a' * 100), 'a' * 100);
      expect(UserProfileDocument.fitFullName('   '), isNull);
      expect(UserProfileDocument.fitFullName(null), isNull);
    });

    test('long provider names are shortened between characters', () {
      expect(UserProfileDocument.fitFullName('a' * 150), 'a' * 100);
      // An emoji (two UTF-16 units) is never cut in half.
      final emoji = UserProfileDocument.fitFullName('${'a' * 99}😀 tail');
      expect(emoji, 'a' * 99);
      // Trailing spaces left by the cut are removed.
      expect(
        UserProfileDocument.fitFullName('${'a' * 95}${' ' * 10}${'b' * 10}'),
        'a' * 95,
      );
      final arabic = UserProfileDocument.fitFullName('مريم ' * 40)!;
      expect(arabic.length, lessThanOrEqualTo(100));
      expect(arabic, isNot(endsWith(' ')));
    });

    test('a long Google name always fits in the Firestore payload, while '
        'the app keeps the full name', () async {
      final longName = 'Maya ${'Long' * 40}';
      final s = _setUp();
      s.auth.googleOutcome = GoogleSignInOutcome(
        account: AuthAccountModel(
          uid: 'google-uid',
          displayName: longName,
          email: 'maya@gmail.com',
        ),
        isNewUser: false,
      );
      await s.repository.initialize();
      final result = await s.repository.signInWithGoogle();
      await s.repository.profileSyncIdle;

      expect(result.user.name, longName);
      final payload = s.profiles.upserts.single.toWritePayload(
        existing: null,
        timestamp: 'TS',
      );
      final stored = payload['fullName'] as String;
      expect(stored.length, lessThanOrEqualTo(AuthLimits.maxNameLength));
      expect(longName, startsWith(stored));
      s.repository.dispose();
    });
  });

  test('firestore.rules require termsAcceptedAt to be the server time', () {
    final rules = File('firestore.rules').readAsStringSync();
    expect(
      rules,
      contains('request.resource.data.termsAcceptedAt == request.time'),
    );
    final create = RegExp(r'allow create:[^;]*;').firstMatch(rules)!.group(0)!;
    expect(create, contains('termsAcceptedNowIfAdded()'));
    expect(create, contains('request.resource.data.createdAt == request.time'));
    final update = RegExp(r'allow update:[^;]*;').firstMatch(rules)!.group(0)!;
    expect(update, contains('keepsWriteOnceFields()'));
    expect(rules, contains('fullName.size() <= 100'));
  });

  test('Firestore errors are classified as permanent or temporary', () {
    bool permanent(String code) =>
        ProfileWriteException.fromCode(code).isPermanent;
    for (final code in [
      'permission-denied',
      'invalid-argument',
      'failed-precondition',
      'not-found',
    ]) {
      expect(permanent(code), isTrue, reason: code);
    }
    for (final code in [
      'unavailable',
      'deadline-exceeded',
      'aborted',
      'resource-exhausted',
      'internal',
      'unknown',
      'unauthenticated',
    ]) {
      expect(permanent(code), isFalse, reason: code);
    }
  });

  group('UserProfileSync', () {
    UserProfileSync sync(
      FakeProfileDataSource profiles,
      LocalKeyValueStore store,
    ) => UserProfileSync(
      remote: profiles,
      store: store,
      retryDelays: const [Duration.zero, Duration.zero],
    );

    const profile = UserProfileDocument(uid: 'u1', email: 'u1@x.io');

    test('a permanent error is not retried, and the change is kept', () async {
      final profiles = FakeProfileDataSource()
        ..failNext.add(ProfileWriteException.fromCode('permission-denied'));
      final store = InMemoryKeyValueStore();
      final writer = sync(profiles, store);

      writer.enqueue(profile);
      await writer.idle;
      expect(profiles.attempts, 1, reason: 'no retries');
      expect(writer.hasPending('u1'), isTrue);
      expect(writer.isStopped('u1'), isTrue);
      expect(await store.getString(UserProfileSync.pendingKey), isNotNull);

      // Flushing again in the same run does not hammer Firestore.
      writer.flush('u1');
      await writer.idle;
      expect(profiles.attempts, 1);

      // A new sign-in queues data and gets one fresh attempt.
      writer.enqueue(profile);
      await writer.idle;
      expect(profiles.attempts, 2);
      expect(profiles.upserts.single.uid, 'u1');
      expect(writer.hasPending('u1'), isFalse);
    });

    test(
      'a permanently failed change is tried again after a restart',
      () async {
        final store = InMemoryKeyValueStore();
        final first = FakeProfileDataSource()
          ..error = ProfileWriteException.fromCode('permission-denied');
        final before = sync(first, store)..enqueue(profile);
        await before.idle;

        // The rules were deployed; the app starts again.
        final second = FakeProfileDataSource();
        final after = sync(second, store);
        await after.restore();
        after.flush('u1');
        await after.idle;
        expect(second.upserts.single.uid, 'u1');
        expect(await store.getString(UserProfileSync.pendingKey), isNull);
      },
    );

    test('temporary errors are retried with the configured delays', () async {
      final profiles = FakeProfileDataSource()
        ..failNext.addAll([
          const ProfileWriteException('unavailable'),
          TimeoutException('slow network'),
        ]);
      final writer = sync(profiles, InMemoryKeyValueStore());

      writer.enqueue(profile);
      await writer.idle;
      expect(profiles.attempts, 3);
      expect(profiles.upserts.single.uid, 'u1');
      expect(writer.hasPending('u1'), isFalse);
    });

    test(
      'temporary errors stop after the last delay and stay queued',
      () async {
        final profiles = FakeProfileDataSource()
          ..error = const ProfileWriteException('unavailable');
        final writer = sync(profiles, InMemoryKeyValueStore());

        writer.enqueue(profile);
        await writer.idle;
        expect(profiles.attempts, 3, reason: 'first try + 2 retries');
        expect(writer.hasPending('u1'), isTrue);
        expect(writer.isStopped('u1'), isFalse);
      },
    );

    test('keeps queued updates for each account separately', () async {
      final profiles = FakeProfileDataSource()..error = Exception('offline');
      final sync = UserProfileSync(
        remote: profiles,
        store: InMemoryKeyValueStore(),
        retryDelays: const [],
      );
      sync.enqueue(const UserProfileDocument(uid: 'a', email: 'a@x.io'));
      await sync.idle;
      profiles.error = null;
      sync.enqueue(const UserProfileDocument(uid: 'b', email: 'b@x.io'));
      await sync.idle;

      expect(profiles.upserts.map((d) => d.uid), ['b']);
      expect(sync.hasPending('a'), isTrue);
      sync.flush('a');
      await sync.idle;
      expect(profiles.upserts.map((d) => d.uid), ['b', 'a']);
    });
  });

  group('LegacyAccountDataCleanup', () {
    test('removes only old account data, once', () async {
      final store = InMemoryKeyValueStore();
      const legacy = {
        'auth.accounts_v1',
        'auth.signed_in',
        'auth.user_id',
        'auth.user_name',
        'auth.user_email',
        'u:maya@example.com:onboarding_profile_v1',
        'u:maya@example.com:logged_meals_v1',
        'u:maya@example.com:saved_recipes_v1',
        'u:maya@example.com:water_consumed_ml',
        'meal_plans_v1_maya@example.com',
        'ai_chat_v1_maya@example.com',
        'profile_settings_v1_maya@example.com',
        'favorite_foods_v1_maya@example.com',
      };
      const kept = {
        'auth.seen_welcome',
        'u:Xy12AbCdEfGh:onboarding_profile_v1',
        'u:guest:saved_recipes_v1',
        'meal_plans_v1_Xy12AbCdEfGh',
        'favorite_foods_v1_guest',
        'auth.pending_profile_sync_v1',
        'some_other_feature_setting',
      };
      for (final key in {...legacy, ...kept}) {
        await store.setString(key, 'x');
      }

      final removed = await LegacyAccountDataCleanup(store).run();
      expect(removed, legacy);
      expect(await store.getKeys(), {
        ...kept,
        LegacyAccountDataCleanup.doneKey,
      });

      // Runs once per install.
      await store.setString('auth.accounts_v1', 'x');
      expect(await LegacyAccountDataCleanup(store).run(), isEmpty);
    });
  });

  test(
    'onboarding reads the signed-in account, even right after sign-in',
    () async {
      final store = InMemoryKeyValueStore();
      await store.setString(
        'u:uid-1:onboarding_profile_v1',
        jsonEncode(
          const OnboardingProfile(
            goal: 'Eat healthier',
            isCompleted: true,
          ).toJson(),
        ),
      );
      final s = _setUp(store: store);
      await s.repository.initialize();
      final onboarding = InMemoryOnboardingRepository(
        store: store,
        authRepository: s.repository,
      );
      await onboarding.initialize();
      expect(onboarding.draft.isCompleted, isFalse, reason: 'guest');

      await _signUpMaya(s.repository); // uid-1
      // The reload triggered by the sign-in may still be reading storage.
      await onboarding.initialize();
      expect(onboarding.draft.isCompleted, isTrue);
      s.repository.dispose();
    },
  );

  group('FirebaseAuthErrorMapper', () {
    test('maps Firebase codes to clear messages', () {
      AuthErrorCode code(String c) =>
          FirebaseAuthErrorMapper.fromFirebaseCode(c).code;
      expect(code('invalid-credential'), AuthErrorCode.invalidCredentials);
      expect(code('wrong-password'), AuthErrorCode.invalidCredentials);
      expect(code('user-not-found'), AuthErrorCode.invalidCredentials);
      expect(code('email-already-in-use'), AuthErrorCode.emailAlreadyInUse);
      expect(code('weak-password'), AuthErrorCode.weakPassword);
      expect(code('invalid-email'), AuthErrorCode.invalidEmail);
      expect(code('network-request-failed'), AuthErrorCode.network);
      expect(code('too-many-requests'), AuthErrorCode.tooManyRequests);
      expect(
        code('account-exists-with-different-credential'),
        AuthErrorCode.accountExistsWithDifferentMethod,
      );
      expect(code('popup-closed-by-user'), AuthErrorCode.cancelled);
      expect(
        FirebaseAuthErrorMapper.fromFirebaseCode('popup-blocked').message,
        contains('Allow pop-ups'),
      );
      expect(code('operation-not-allowed'), AuthErrorCode.unavailable);
      final unknown = FirebaseAuthErrorMapper.fromFirebaseCode('internal');
      expect(unknown.code, AuthErrorCode.unknown);
      expect(unknown.message, 'Something went wrong. Please try again.');
    });

    test('maps Google Sign-In codes', () {
      expect(
        FirebaseAuthErrorMapper.fromGoogleCode('canceled').code,
        AuthErrorCode.cancelled,
      );
      expect(
        FirebaseAuthErrorMapper.fromGoogleCode('clientConfigurationError').code,
        AuthErrorCode.unavailable,
      );
    });
  });

  test('accounts without a display name get one from the email', () {
    expect(
      const AuthAccountModel(
        uid: 'u',
        email: 'maya.lee@example.com',
      ).toDomain().name,
      'Maya Lee',
    );
    expect(AuthAccountModel.nameFromEmail(''), 'Friend');
  });

  group('AuthSessionBloc with Firebase', () {
    Future<AuthSessionState> next(
      AuthSessionBloc bloc,
      AuthSessionStatus status,
    ) => bloc.stream.firstWhere((state) => state.status == status);

    test('email sign-up is new, email sign-in is returning', () async {
      final s = _setUp();
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);

      var signedIn = next(bloc, AuthSessionStatus.signedIn);
      bloc.add(
        const SignUpRequested(
          name: 'Maya',
          email: 'maya@example.com',
          password: 'Password1',
        ),
      );
      expect((await signedIn).isNewUser, isTrue);

      final out = next(bloc, AuthSessionStatus.signedOut);
      bloc.add(const SignOutRequested());
      await out;

      signedIn = next(bloc, AuthSessionStatus.signedIn);
      bloc.add(
        const SignInRequested(email: 'maya@example.com', password: 'Password1'),
      );
      expect((await signedIn).isNewUser, isFalse);
    });

    test('a new Google user from Sign In is asked for the terms', () async {
      final s = _setUp();
      s.auth.googleOutcome = _newGoogle;
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);

      final asked = next(bloc, AuthSessionStatus.termsRequired);
      bloc.add(const GoogleSignInRequested());
      await asked;

      final signedIn = next(bloc, AuthSessionStatus.signedIn);
      bloc.add(const TermsAccepted());
      final state = await signedIn;
      expect(state.isNewUser, isTrue);
      await s.repository.profileSyncIdle;
      expect(s.profiles.upserts.single.termsAccepted, isTrue);
    });

    test('declining the terms signs out with an explanation', () async {
      final s = _setUp();
      s.auth.googleOutcome = _newGoogle;
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);

      final asked = next(bloc, AuthSessionStatus.termsRequired);
      bloc.add(const GoogleSignInRequested());
      await asked;

      final out = next(bloc, AuthSessionStatus.signedOut);
      bloc.add(const TermsDeclined());
      final state = await out;
      expect(state.message, AuthSessionBloc.termsDeclinedMessage);
      expect(state.user, isNull);
      expect(s.auth.deletedAccounts, 1);
    });

    test(
      'Google from Sign Up with the terms ticked needs no extra step',
      () async {
        final s = _setUp();
        s.auth.googleOutcome = _newGoogle;
        final bloc = _bloc(s.repository);
        addTearDown(bloc.close);

        final states = <AuthSessionStatus>[];
        final sub = bloc.stream.listen((s) => states.add(s.status));
        final signedIn = next(bloc, AuthSessionStatus.signedIn);
        bloc.add(const GoogleSignInRequested(termsAccepted: true));
        expect((await signedIn).isNewUser, isTrue);
        await sub.cancel();
        expect(states, isNot(contains(AuthSessionStatus.termsRequired)));
      },
    );

    test('closing the Google picker is not an error', () async {
      final s = _setUp();
      s.auth.googleError = FirebaseAuthErrorMapper.fromGoogleCode('canceled');
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);

      final states = <AuthSessionState>[];
      final sub = bloc.stream.listen(states.add);
      bloc.add(const GoogleSignInRequested());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();

      expect(states.last.status, AuthSessionStatus.signedOut);
      expect(states.last.message, isNull);
      expect(states.any((s) => s.status == AuthSessionStatus.failure), isFalse);
    });

    test('an account conflict shows a clear message', () async {
      final s = _setUp();
      s.auth.googleError = FirebaseAuthErrorMapper.fromFirebaseCode(
        'account-exists-with-different-credential',
      );
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);

      final failed = next(bloc, AuthSessionStatus.failure);
      bloc.add(const GoogleSignInRequested());
      expect(
        (await failed).message,
        'This email already has an account. Sign in with your email and '
        'password.',
      );
    });

    test('password reset always shows the same message', () async {
      final s = _setUp();
      s.auth.resetError = FirebaseAuthErrorMapper.fromFirebaseCode(
        'user-not-found',
      );
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);

      final sent = bloc.stream.firstWhere(
        (state) => state.message == AuthSessionBloc.passwordResetSentMessage,
      );
      bloc.add(const PasswordResetEmailRequested(email: 'nobody@example.com'));
      expect((await sent).status, AuthSessionStatus.signedOut);
    });

    test('an outside sign-out signs the app out', () async {
      final s = _setUp();
      s.auth.googleOutcome = _returningGoogle;
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);

      final signedIn = next(bloc, AuthSessionStatus.signedIn);
      bloc.add(const GoogleSignInRequested());
      await signedIn;

      final signedOut = next(bloc, AuthSessionStatus.signedOut);
      s.auth.emit(null);
      expect((await signedOut).user, isNull);
    });
  });

  group('Auth screens and routing', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
      }
    }

    Future<_Setup> launch(
      WidgetTester tester,
      String location, {
      AuthAccountModel? signedIn,
      Map<String, Object> preferences = const {},
      GoogleSignInOutcome google = _returningGoogle,
      Duration? restoreDelay,
      Duration restoreTimeout = const Duration(milliseconds: 200),
      Duration revalidateInterval = const Duration(minutes: 5),
      OnboardingRemoteDataSource? onboardingRemote,
    }) async {
      SharedPreferences.setMockInitialValues(preferences);
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final s = _setUp(
        signedIn: signedIn,
        restoreTimeout: restoreTimeout,
        revalidateInterval: revalidateInterval,
      );
      s.auth.googleOutcome = google;
      s.auth.restoreDelay = restoreDelay;
      AppRouter.router.go(location);
      await tester.pumpWidget(
        NutriVisionApp(
          authRepository: s.repository,
          onboardingRemoteDataSource: onboardingRemote,
        ),
      );
      await settle(tester);
      return s;
    }

    testWidgets('Sign In offers Google below the main button', (tester) async {
      await launch(tester, '/sign-in');
      expect(find.text(GoogleSignInButton.label), findsOneWidget);
      expect(find.text('or'), findsOneWidget);
      final signIn = tester.getRect(find.text('Sign In').last);
      final google = tester.getRect(find.text(GoogleSignInButton.label));
      expect(google.top, greaterThan(signIn.bottom));
      expect(
        tester.getSize(find.byType(GoogleSignInButton)).height,
        greaterThanOrEqualTo(44),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('forgot password asks only for the email', (tester) async {
      await launch(tester, '/sign-in');
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();

      expect(find.text('Registered email'), findsOneWidget);
      expect(find.text('Send link'), findsOneWidget);
      expect(find.text('New password'), findsNothing);
      expect(find.text('Confirm password'), findsNothing);
    });

    testWidgets('Sign Up shows the name limit and does not cut the name', (
      tester,
    ) async {
      final s = await launch(tester, '/sign-up');
      final longName = 'a' * (AuthLimits.maxNameLength + 1);
      await tester.enterText(find.byType(TextFormField).first, longName);
      await tester.pump();

      expect(find.text(AuthValidation.nameTooLongMessage), findsOneWidget);
      final field = tester.widget<TextFormField>(
        find.byType(TextFormField).first,
      );
      expect(field.controller!.text, longName, reason: 'not truncated');

      final create = find.text('Create account');
      await tester.ensureVisible(create);
      await tester.pump();
      await tester.tap(create);
      await tester.pump();
      // The inline message plus the validation toast; no account created.
      expect(find.text(AuthValidation.nameTooLongMessage), findsNWidgets(2));
      expect(s.repository.currentUser, isNull);

      await tester.enterText(
        find.byType(TextFormField).first,
        'a' * AuthLimits.maxNameLength,
      );
      await tester.pump(const Duration(seconds: 5));
      expect(find.text(AuthValidation.nameTooLongMessage), findsNothing);
    });

    // Owner report, 2026-12-03: going back from onboarding reopened the
    // filled Sign Up form, and Create account then failed with "An account
    // already exists for this email".
    Future<void> createAccount(WidgetTester tester) async {
      AppRouter.router.pushNamed('sign-up');
      await settle(tester);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Noor');
      await tester.enterText(fields.at(1), 'noor@example.com');
      await tester.enterText(fields.at(2), 'Password1');
      await tester.enterText(fields.at(3), 'Password1');
      await tester.pump();
      final terms = find.byType(TermsAgreement);
      await tester.ensureVisible(terms);
      await tester.pump();
      await tester.tap(terms);
      await tester.pump();
      final create = find.text('Create account');
      await tester.ensureVisible(create);
      await tester.pump();
      await tester.tap(create);
      await settle(tester);
      expect(find.byType(GoalScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    }

    Future<void> tapBack(WidgetTester tester) async {
      await tester.tap(find.text('Back'));
      await settle(tester);
    }

    testWidgets('back from the first onboarding step after creating an '
        'account never reopens Sign Up', (tester) async {
      final s = await launch(tester, '/welcome');
      await createAccount(tester);

      await tapBack(tester);

      expect(find.byType(SignUpScreen), findsNothing);
      expect(find.byType(SignOutConfirmationDialog), findsOneWidget);
      expect(s.repository.currentUser, isNotNull);
    });

    testWidgets('cancelling keeps the user in onboarding, signed in', (
      tester,
    ) async {
      final s = await launch(tester, '/welcome');
      await createAccount(tester);

      await tapBack(tester);
      await tester.tap(find.text('Cancel'));
      await settle(tester);

      expect(find.byType(SignOutConfirmationDialog), findsNothing);
      expect(find.byType(GoalScreen), findsOneWidget);
      expect(s.repository.currentUser, isNotNull);
    });

    testWidgets('confirming signs out and returns to Welcome', (tester) async {
      final s = await launch(tester, '/welcome');
      await createAccount(tester);

      await tapBack(tester);
      await tester.tap(find.text('Sign out'));
      await settle(tester);

      expect(s.repository.currentUser, isNull);
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(GoalScreen), findsNothing);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a returning user resuming onboarding is asked before '
        'leaving it', (tester) async {
      await launch(
        tester,
        '/splash',
        signedIn: const AuthAccountModel(
          uid: 'uid-9',
          displayName: 'Maya',
          email: 'maya@example.com',
        ),
      );
      expect(find.byType(GoalScreen), findsOneWidget);

      await tapBack(tester);

      expect(find.byType(SignOutConfirmationDialog), findsOneWidget);
      expect(find.byType(WelcomeScreen), findsNothing);
    });

    testWidgets('Sign Up needs the terms before continuing with Google', (
      tester,
    ) async {
      final s = await launch(tester, '/sign-up', google: _newGoogle);
      final google = find.text(GoogleSignInButton.label);
      await tester.ensureVisible(google);
      await tester.pump();
      await tester.tap(google);
      await tester.pump();

      expect(s.auth.googleCalls, 0);
      expect(find.text('Please accept the terms to continue.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a new Google user on Sign In accepts the terms, then '
        'starts onboarding', (tester) async {
      final s = await launch(tester, '/sign-in', google: _newGoogle);
      await tester.ensureVisible(find.text(GoogleSignInButton.label));
      await tester.pump();
      await tester.tap(find.text(GoogleSignInButton.label));
      await settle(tester);

      expect(find.text('One last step'), findsOneWidget);
      await tester.tap(find.text('Accept & continue'));
      await settle(tester);

      expect(find.byType(GoalScreen), findsOneWidget);
      await s.repository.profileSyncIdle;
      expect(s.profiles.upserts.single.termsAccepted, isTrue);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('declining the terms keeps the user on Sign In', (
      tester,
    ) async {
      final s = await launch(tester, '/sign-in', google: _newGoogle);
      await tester.ensureVisible(find.text(GoogleSignInButton.label));
      await tester.pump();
      await tester.tap(find.text(GoogleSignInButton.label));
      await settle(tester);

      await tester.tap(find.text('Cancel'));
      await settle(tester);

      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.text(AuthSessionBloc.termsDeclinedMessage), findsOneWidget);
      expect(s.auth.deletedAccounts, 1);
      await tester.pump(const Duration(seconds: 5));
    });

    const maya = AuthAccountModel(
      uid: 'uid-9',
      displayName: 'Maya',
      email: 'maya@example.com',
    );

    testWidgets('a returning user who finished onboarding opens Home', (
      tester,
    ) async {
      await launch(
        tester,
        '/splash',
        signedIn: maya,
        preferences: {
          'u:uid-9:onboarding_profile_v1': jsonEncode(
            const OnboardingProfile(
              goal: 'Eat healthier',
              isCompleted: true,
            ).toJson(),
          ),
        },
      );
      expect(find.byType(HomeScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('a returning user who did not finish onboarding resumes it', (
      tester,
    ) async {
      await launch(
        tester,
        '/splash',
        signedIn: maya,
        preferences: {
          'u:uid-9:onboarding_profile_v1': jsonEncode(
            const OnboardingProfile(goal: 'Eat healthier').toJson(),
          ),
        },
      );
      expect(find.byType(GoalScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
    });

    testWidgets('a returning user on a new device starts onboarding', (
      tester,
    ) async {
      await launch(tester, '/splash', signedIn: maya);
      expect(find.byType(GoalScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
    });

    // Phase 4 (D4): the profile is synced in Firestore.
    testWidgets('a new device opens Home with the profile saved elsewhere', (
      tester,
    ) async {
      final remote = FakeOnboardingRemote()
        ..seedServer(
          'uid-9',
          const OnboardingProfile(goal: 'Eat healthier', isCompleted: true),
        );
      await launch(tester, '/splash', signedIn: maya, onboardingRemote: remote);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(remote.writes, isEmpty);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('a new device that is offline asks to retry instead of '
        'restarting onboarding', (tester) async {
      final remote = FakeOnboardingRemote(online: false)
        ..seedServer(
          'uid-9',
          const OnboardingProfile(goal: 'Eat healthier', isCompleted: true),
        );
      await launch(tester, '/splash', signedIn: maya, onboardingRemote: remote);
      // Past the profile wait (8 s) and the Splash failsafe.
      await tester.pump(const Duration(seconds: 9));
      await tester.pump(const Duration(seconds: 6));

      expect(find.text('We couldn’t load your profile'), findsOneWidget);
      expect(find.byType(GoalScreen), findsNothing);
      expect(find.byType(HomeScreen), findsNothing);
      expect(remote.writes, isEmpty, reason: 'the saved profile is kept');

      remote.goOnline();
      await tester.pump();
      await tester.tap(find.text('Try again'));
      await settle(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    // --- Session protection (H1), double submit (H2), splash (M4) ---

    final completedProfile = <String, Object>{
      'u:uid-9:onboarding_profile_v1': jsonEncode(
        const OnboardingProfile(
          goal: 'Eat healthier',
          isCompleted: true,
        ).toJson(),
      ),
    };

    Future<void> pumpBriefly(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('a session ended outside the app leaves Home for Sign In '
        'with one warning', (tester) async {
      final s = await launch(
        tester,
        '/splash',
        signedIn: maya,
        preferences: completedProfile,
      );
      expect(find.byType(HomeScreen), findsOneWidget);

      s.auth.emit(null); // For example, the account was disabled.
      await pumpBriefly(tester);

      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.text(AuthSessionBloc.sessionEndedMessage), findsOneWidget);
      expect(s.auth.deletedAccounts, 0);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('a session ended during onboarding opened with push over a '
        'public route leaves for Sign In', (tester) async {
      final s = await launch(
        tester,
        '/splash',
        signedIn: maya,
        preferences: completedProfile,
      );
      expect(find.byType(HomeScreen), findsOneWidget);

      // Same stack as after creating an account: onboarding pushed over
      // the public Sign Up route.
      AppRouter.router.go('/sign-up');
      await pumpBriefly(tester);
      unawaited(AppRouter.router.pushNamed('onboarding-goal'));
      await pumpBriefly(tester);
      expect(find.byType(GoalScreen), findsOneWidget);

      s.auth.emit(null);
      await pumpBriefly(tester);

      expect(find.byType(GoalScreen), findsNothing);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.text(AuthSessionBloc.sessionEndedMessage), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('returning to the app checks the session and ends a '
        'disabled account', (tester) async {
      final s = await launch(
        tester,
        '/splash',
        signedIn: maya,
        preferences: completedProfile,
        revalidateInterval: Duration.zero,
      );
      expect(find.byType(HomeScreen), findsOneWidget);
      final checksAtStart = s.auth.reloads;

      s.auth.reloadError = FirebaseAuthErrorMapper.fromFirebaseCode(
        'user-disabled',
      );
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await pumpBriefly(tester);

      expect(s.auth.reloads, greaterThan(checksAtStart));
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.text(AuthSessionBloc.sessionEndedMessage), findsOneWidget);
      expect(s.auth.deletedAccounts, 0, reason: 'accounts are never deleted');
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Sign In is disabled while a request runs', (tester) async {
      final s = await launch(tester, '/sign-in');
      final gate = Completer<void>();
      s.auth.signInGate = gate;
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'maya@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'Password1');
      final button = find.widgetWithText(FilledButton, 'Sign In');
      await tester.ensureVisible(button);
      await tester.pump();

      await tester.tap(button);
      await tester.pump();
      expect(tester.widget<FilledButton>(button).onPressed, isNull);

      gate.complete();
      await pumpBriefly(tester);
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('Splash waits for a slow session restore instead of sending '
        'a signed-in user to Sign In', (tester) async {
      await launch(
        tester,
        '/splash',
        signedIn: maya,
        preferences: completedProfile,
        restoreDelay: const Duration(seconds: 5),
        restoreTimeout: const Duration(seconds: 10),
      );
      // Past the old 3.2-second failsafe, still waiting.
      expect(find.byType(SignInScreen), findsNothing);
      expect(find.byType(WelcomeScreen), findsNothing);

      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('Session revalidation (H1)', () {
    const maya = AuthAccountModel(
      uid: 'uid-9',
      displayName: 'Maya',
      email: 'maya@example.com',
    );

    for (final code in const [
      'user-disabled',
      'user-not-found',
      'user-token-expired',
      'invalid-user-token',
    ]) {
      test(
        'a restored session is signed out on "$code", never deleted',
        () async {
          final s = _setUp(signedIn: maya);
          s.auth.reloadError = FirebaseAuthErrorMapper.fromFirebaseCode(code);
          final cleared = s.repository.userChanges.firstWhere((u) => u == null);
          await s.repository.initialize();
          await s.repository.revalidationIdle;
          await cleared;

          expect(s.repository.currentUser, isNull);
          expect(s.repository.currentScopeId, 'guest');
          expect(s.auth.signOuts, 1);
          expect(s.auth.deletedAccounts, 0);
          s.repository.dispose();
        },
      );
    }

    test('offline or unknown failures keep the session', () async {
      for (final code in const ['network-request-failed', 'something-new']) {
        final s = _setUp(signedIn: maya);
        s.auth.reloadError = FirebaseAuthErrorMapper.fromFirebaseCode(code);
        await s.repository.initialize();
        await s.repository.revalidationIdle;
        expect(s.repository.currentUser?.id, 'uid-9', reason: code);
        expect(s.auth.signOuts, 0, reason: code);
        s.repository.dispose();
      }
    });

    test('checks run at most once per interval', () async {
      var now = DateTime(2026, 11, 30, 9);
      final s = _setUp(signedIn: maya, clock: () => now);
      await s.repository.initialize();
      await s.repository.revalidationIdle;
      expect(s.auth.reloads, 1, reason: 'checked after the restore');

      await s.repository.revalidateSession();
      expect(s.auth.reloads, 1);

      now = now.add(const Duration(minutes: 5));
      await s.repository.revalidateSession();
      expect(s.auth.reloads, 2);
      s.repository.dispose();
    });

    test('a signed-out device is not checked', () async {
      final s = _setUp();
      await s.repository.initialize();
      await s.repository.revalidateSession();
      expect(s.auth.reloads, 0);
      s.repository.dispose();
    });
  });

  group('AuthSessionBloc: session protection, double submit, sign-out', () {
    Future<AuthSessionState> next(
      AuthSessionBloc bloc,
      bool Function(AuthSessionState) test,
    ) => bloc.stream.firstWhere(test);

    Future<AuthSessionBloc> signedInWithGoogle(_Setup s) async {
      s.auth.googleOutcome = _returningGoogle;
      final bloc = _bloc(s.repository);
      final signedIn = next(
        bloc,
        (x) => x.status == AuthSessionStatus.signedIn,
      );
      bloc.add(const GoogleSignInRequested());
      await signedIn;
      return bloc;
    }

    test(
      'a session ending while the state is "failure" is not missed',
      () async {
        final s = _setUp();
        final bloc = await signedInWithGoogle(s);
        addTearDown(bloc.close);

        s.auth.resetError = FirebaseAuthErrorMapper.fromFirebaseCode(
          'too-many-requests',
        );
        final failed = next(bloc, (x) => x.status == AuthSessionStatus.failure);
        bloc.add(const PasswordResetEmailRequested(email: 'maya@gmail.com'));
        expect((await failed).user, isNotNull);

        final ended = next(
          bloc,
          (x) => x.signOutReason == AuthSignOutReason.sessionEnded,
        );
        s.auth.emit(null);
        final state = await ended;
        expect(state.status, AuthSessionStatus.signedOut);
        expect(state.user, isNull);
        expect(state.message, AuthSessionBloc.sessionEndedMessage);
      },
    );

    test(
      'the app\'s own sign-out is "userRequested", not "sessionEnded"',
      () async {
        final s = _setUp();
        final bloc = await signedInWithGoogle(s);
        addTearDown(bloc.close);

        final states = <AuthSessionState>[];
        final sub = bloc.stream.listen(states.add);
        addTearDown(sub.cancel);
        bloc.add(const SignOutRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(bloc.state.status, AuthSessionStatus.signedOut);
        expect(bloc.state.signOutReason, AuthSignOutReason.userRequested);
        expect(
          states.where(
            (x) => x.signOutReason == AuthSignOutReason.sessionEnded,
          ),
          isEmpty,
        );
      },
    );

    test('a failed sign-out keeps the user signed in and says so', () async {
      final s = _setUp();
      final bloc = await signedInWithGoogle(s);
      addTearDown(bloc.close);

      s.auth.signOutError = FirebaseAuthErrorMapper.fromFirebaseCode(
        'network-request-failed',
      );
      final failed = next(
        bloc,
        (x) => x.message == AuthSessionBloc.signOutFailedMessage,
      );
      bloc.add(const SignOutRequested());
      final state = await failed;

      expect(state.status, AuthSessionStatus.signedIn);
      expect(state.user?.id, 'google-uid');
      expect(s.repository.currentUser?.id, 'google-uid');
      expect(s.auth.signOuts, 0);
    });

    test('revalidating ends a deleted account\'s session', () async {
      final s = _setUp();
      final bloc = await signedInWithGoogle(s);
      addTearDown(bloc.close);

      s.auth.reloadError = FirebaseAuthErrorMapper.fromFirebaseCode(
        'user-not-found',
      );
      final ended = next(
        bloc,
        (x) => x.signOutReason == AuthSignOutReason.sessionEnded,
      );
      bloc.add(const AuthSessionRevalidateRequested());
      await ended;
      expect(s.auth.deletedAccounts, 0);
    });

    test('a double tap on Create account creates one account', () async {
      final s = _setUp();
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);
      final states = <AuthSessionState>[];
      final sub = bloc.stream.listen(states.add);
      addTearDown(sub.cancel);

      const event = SignUpRequested(
        name: 'Maya',
        email: 'maya@example.com',
        password: 'Password1',
      );
      bloc
        ..add(event)
        ..add(event);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.status, AuthSessionStatus.signedIn);
      expect(
        states.where((x) => x.status == AuthSessionStatus.failure),
        isEmpty,
      );
      expect(
        states.where((x) => x.status == AuthSessionStatus.loading),
        hasLength(1),
      );
    });

    test('a double tap on Google or Sign In sends one request', () async {
      final s = _setUp();
      s.auth.googleOutcome = _returningGoogle;
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);

      bloc
        ..add(const GoogleSignInRequested())
        ..add(const GoogleSignInRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(s.auth.googleCalls, 1);
      expect(bloc.state.status, AuthSessionStatus.signedIn);
    });
  });

  group('Google terms for returning accounts (M1)', () {
    test('a returning account without recorded terms is asked', () async {
      final s = _setUp();
      s.auth.googleOutcome = _returningGoogle;
      s.profiles.termsRecorded = false;
      await s.repository.initialize();

      final result = await s.repository.signInWithGoogle();
      await s.repository.profileSyncIdle;
      expect(result.requiresTermsAcceptance, isTrue);
      expect(result.isNewUser, isFalse);
      expect(s.profiles.upserts, isEmpty);
      expect(
        await s.store.getBool(FirebaseAuthRepository.pendingTermsNewKey),
        isFalse,
      );
      s.repository.dispose();
    });

    test('a returning account with recorded terms signs in directly', () async {
      final s = _setUp();
      s.auth.googleOutcome = _returningGoogle;
      await s.repository.initialize();

      final result = await s.repository.signInWithGoogle();
      expect(result.requiresTermsAcceptance, isFalse);
      expect(s.profiles.termsChecks, 1);
      s.repository.dispose();
    });

    test('when the terms cannot be checked, the user is asked', () async {
      final s = _setUp();
      s.auth.googleOutcome = _returningGoogle;
      s.profiles.termsError = const ProfileWriteException('unavailable');
      await s.repository.initialize();

      final result = await s.repository.signInWithGoogle();
      expect(result.requiresTermsAcceptance, isTrue);
      s.repository.dispose();
    });

    test('an acceptance queued on this device counts without a read', () async {
      final store = InMemoryKeyValueStore();
      await store.setString(
        UserProfileSync.pendingKey,
        jsonEncode({
          'google-uid': const UserProfileDocument(
            uid: 'google-uid',
            email: 'maya@gmail.com',
            termsAccepted: true,
          ).toJson(),
        }),
      );
      final s = _setUp(store: store);
      s.auth.googleOutcome = _returningGoogle;
      s.profiles.termsRecorded = false;
      await s.repository.initialize();

      final result = await s.repository.signInWithGoogle();
      expect(result.requiresTermsAcceptance, isFalse);
      expect(s.profiles.termsChecks, 0);
      s.repository.dispose();
    });

    test(
      'the Sign Up checkbox counts as acceptance for a returning account',
      () async {
        final s = _setUp();
        s.auth.googleOutcome = _returningGoogle;
        s.profiles.termsRecorded = false;
        await s.repository.initialize();

        final result = await s.repository.signInWithGoogle(termsAccepted: true);
        await s.repository.profileSyncIdle;
        expect(result.requiresTermsAcceptance, isFalse);
        expect(s.profiles.termsChecks, 0);
        expect(s.profiles.upserts.single.termsAccepted, isTrue);
        s.repository.dispose();
      },
    );

    test(
      'declining as a returning account signs out and keeps the account',
      () async {
        final s = _setUp();
        s.auth.googleOutcome = _returningGoogle;
        s.profiles.termsRecorded = false;
        await s.repository.initialize();
        await s.repository.signInWithGoogle();

        await s.repository.declineTerms();
        expect(s.auth.deletedAccounts, 0);
        expect(s.auth.signOuts, 1);
        expect(s.repository.currentUser, isNull);
        expect(
          await s.store.getString(FirebaseAuthRepository.pendingTermsKey),
          isNull,
        );
        expect(
          await s.store.getBool(FirebaseAuthRepository.pendingTermsNewKey),
          isNull,
        );
        s.repository.dispose();
      },
    );

    test('closing the app while a returning account is asked only signs '
        'it out', () async {
      final store = InMemoryKeyValueStore();
      await store.setString(
        FirebaseAuthRepository.pendingTermsKey,
        'google-uid',
      );
      await store.setBool(FirebaseAuthRepository.pendingTermsNewKey, false);
      final s = _setUp(store: store, signedIn: _googleAccount);
      await s.repository.initialize();

      expect(s.auth.deletedAccounts, 0);
      expect(s.auth.signOuts, 1);
      expect(s.repository.currentUser, isNull);
      expect(
        await store.getString(FirebaseAuthRepository.pendingTermsKey),
        isNull,
      );
      s.repository.dispose();
    });

    test('closing the app during the terms check of a returning account '
        'neither deletes it nor skips the terms', () async {
      final store = InMemoryKeyValueStore();
      final s = _setUp(store: store);
      s.auth.googleOutcome = _returningGoogle;
      s.profiles.termsRecorded = false;
      final gate = Completer<void>();
      s.profiles.termsGate = gate;
      await s.repository.initialize();

      final signIn = s.repository.signInWithGoogle();
      while (s.profiles.termsChecks == 0) {
        await Future<void>.delayed(Duration.zero);
      }
      // The check is still running: the sign-in is already recorded as a
      // pending, returning account.
      expect(
        await store.getString(FirebaseAuthRepository.pendingTermsKey),
        'google-uid',
      );
      expect(
        await store.getBool(FirebaseAuthRepository.pendingTermsNewKey),
        isFalse,
      );

      // The app closes here. On the next start Firebase restores the
      // signed-in account from the device.
      final restarted = _setUp(store: store, signedIn: _googleAccount);
      await restarted.repository.initialize();

      expect(restarted.repository.currentUser, isNull, reason: 'no bypass');
      expect(restarted.auth.signOuts, 1);
      expect(restarted.auth.deletedAccounts, 0, reason: 'account kept');
      expect(restarted.profiles.upserts, isEmpty);
      expect(
        await store.getString(FirebaseAuthRepository.pendingTermsKey),
        isNull,
      );
      expect(
        await store.getBool(FirebaseAuthRepository.pendingTermsNewKey),
        isNull,
      );

      gate.complete();
      await signIn;
      s.repository.dispose();
      restarted.repository.dispose();
    });

    test('a confirmed acceptance clears the pending sign-in', () async {
      final s = _setUp();
      s.auth.googleOutcome = _returningGoogle;
      await s.repository.initialize();

      final result = await s.repository.signInWithGoogle();
      expect(result.requiresTermsAcceptance, isFalse);
      expect(
        await s.store.getString(FirebaseAuthRepository.pendingTermsKey),
        isNull,
      );
      expect(
        await s.store.getBool(FirebaseAuthRepository.pendingTermsNewKey),
        isNull,
      );
      s.repository.dispose();
    });

    test('bloc: accepting keeps a returning account out of onboarding; '
        'declining explains why', () async {
      final s = _setUp();
      s.auth.googleOutcome = _returningGoogle;
      s.profiles.termsRecorded = false;
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);

      var asked = bloc.stream.firstWhere(
        (x) => x.status == AuthSessionStatus.termsRequired,
      );
      bloc.add(const GoogleSignInRequested());
      expect((await asked).isNewUser, isFalse);

      final signedIn = bloc.stream.firstWhere(
        (x) => x.status == AuthSessionStatus.signedIn,
      );
      bloc.add(const TermsAccepted());
      expect((await signedIn).isNewUser, isFalse);
      await s.repository.profileSyncIdle;
      expect(s.profiles.upserts.last.termsAccepted, isTrue);

      final out = bloc.stream.firstWhere(
        (x) => x.status == AuthSessionStatus.signedOut,
      );
      bloc.add(const SignOutRequested());
      await out;

      asked = bloc.stream.firstWhere(
        (x) => x.status == AuthSessionStatus.termsRequired,
      );
      bloc.add(const GoogleSignInRequested());
      await asked;
      final declined = bloc.stream.firstWhere(
        (x) => x.status == AuthSessionStatus.signedOut,
      );
      bloc.add(const TermsDeclined());
      expect((await declined).message, AuthSessionBloc.termsRequiredMessage);
      expect(s.auth.deletedAccounts, 0);
    });
  });

  group('Offline profile sync (M2)', () {
    test('estimated (pending) server timestamps are not written again', () {
      const profile = UserProfileDocument(
        uid: 'uid-1',
        email: 'maya@example.com',
        termsAccepted: true,
      );
      // With ServerTimestampBehavior.estimate, a pending write reads back a
      // value instead of null.
      final pending = profile.toWritePayload(
        existing: {
          'createdAt': DateTime(2026, 11, 30),
          'termsAcceptedAt': DateTime(2026, 11, 30),
          'preferences': <String, dynamic>{},
        },
        timestamp: 'server-time',
      );
      expect(pending.containsKey('createdAt'), isFalse);
      expect(pending.containsKey('termsAcceptedAt'), isFalse);
      expect(pending['updatedAt'], 'server-time');
    });

    test('the Firestore reads use estimated server timestamps', () {
      final source = File(
        'lib/features/auth/data/datasources/user_profile_remote_data_source.dart',
      ).readAsStringSync();
      expect(
        source,
        contains('serverTimestampBehavior: ServerTimestampBehavior.estimate'),
      );
      expect(RegExp(r'\.get\(\)').hasMatch(source), isFalse);
    });

    test('a write whose retries ran out is retried on revalidation', () async {
      final s = _setUp();
      s.auth.googleOutcome = _returningGoogle;
      await s.repository.initialize();
      s.profiles.failNext.add(const ProfileWriteException('unavailable'));

      await s.repository.signInWithGoogle();
      await s.repository.profileSyncIdle;
      expect(s.profiles.upserts, isEmpty);

      await s.repository.revalidateSession();
      await s.repository.profileSyncIdle;
      expect(s.profiles.upserts, hasLength(1));
      s.repository.dispose();
    });

    test(
      'a permanently rejected write is not retried on revalidation',
      () async {
        final s = _setUp();
        s.auth.googleOutcome = _returningGoogle;
        await s.repository.initialize();
        s.profiles.failNext.add(
          ProfileWriteException.fromCode('permission-denied'),
        );

        await s.repository.signInWithGoogle();
        await s.repository.profileSyncIdle;
        await s.repository.revalidateSession();
        await s.repository.profileSyncIdle;
        expect(s.profiles.attempts, 1);
        expect(s.profiles.upserts, isEmpty);
        s.repository.dispose();
      },
    );
  });

  group('Firebase error mappings (L6)', () {
    test('session, network, quota, and setup codes map to safe messages', () {
      const expected = {
        'user-token-expired': AuthErrorCode.sessionExpired,
        'invalid-user-token': AuthErrorCode.sessionExpired,
        'web-network-request-failed': AuthErrorCode.network,
        'quota-exceeded': AuthErrorCode.tooManyRequests,
        'invalid-api-key': AuthErrorCode.unavailable,
        'app-not-authorized': AuthErrorCode.unavailable,
        'user-mismatch': AuthErrorCode.invalidCredentials,
      };
      for (final entry in expected.entries) {
        final error = FirebaseAuthErrorMapper.fromFirebaseCode(entry.key);
        expect(error.code, entry.value, reason: entry.key);
        expect(error.message, isNot(contains(entry.key)));
      }
    });

    test('internal-error shows the general message, not "No internet"', () {
      final error = FirebaseAuthErrorMapper.fromFirebaseCode('internal-error');
      expect(error.code, AuthErrorCode.unknown);
      expect(error.message, 'Something went wrong. Please try again.');
      expect(error.message.toLowerCase(), isNot(contains('internet')));
      expect(
        FirebaseAuthErrorMapper.fromFirebaseCode('network-request-failed').code,
        AuthErrorCode.network,
        reason: 'real network failures keep the connection message',
      );
    });
  });

  // Phase 3 (docs/user-data-architecture.md, D5): queued Firestore writes
  // get a chance to reach the server under the account that made them.
  group('FirebaseAuthRepository: pending writes on sign-out', () {
    test('waits for pending writes before signing out', () async {
      final events = <String>[];
      late _Setup s;
      s = _setUp(
        waitForPendingWrites: () async {
          events.add('flush (signed out: ${s.auth.signOuts})');
        },
      );
      s.auth.googleOutcome = _returningGoogle;
      await s.repository.initialize();
      await s.repository.signInWithGoogle();

      await s.repository.signOut();
      events.add('signed out: ${s.auth.signOuts}');

      expect(events, ['flush (signed out: 0)', 'signed out: 1']);
      expect(s.repository.currentUser, isNull);
      s.repository.dispose();
    });

    test('signs out after the timeout when writes cannot be sent', () async {
      final neverSent = Completer<void>();
      final s = _setUp(waitForPendingWrites: () => neverSent.future);
      s.auth.googleOutcome = _returningGoogle;
      await s.repository.initialize();
      await s.repository.signInWithGoogle();

      await s.repository.signOut(); // Offline: the wait times out (100 ms).

      expect(s.auth.signOuts, 1);
      expect(s.repository.currentUser, isNull);
      expect(s.repository.lastSignOutLeftUnsyncedChanges, isTrue);
      s.repository.dispose();
    });

    test('the user is warned only when changes were left unsynced', () async {
      final neverSent = Completer<void>();
      var offline = true;
      final s = _setUp(
        waitForPendingWrites: () =>
            offline ? neverSent.future : Future<void>.value(),
      );
      s.auth.googleOutcome = _returningGoogle;
      await s.repository.initialize();
      final bloc = _bloc(s.repository);
      addTearDown(bloc.close);

      await s.repository.signInWithGoogle();
      bloc.add(const SignOutRequested());
      final offlineSignOut = await bloc.stream.firstWhere(
        (x) => x.status == AuthSessionStatus.signedOut,
      );
      expect(offlineSignOut.message, AuthSessionBloc.unsyncedChangesMessage);
      expect(
        AuthNavigation.signedOutMessageType(offlineSignOut.message!),
        AppToastType.warning,
      );

      offline = false;
      await s.repository.signInWithGoogle();
      bloc.add(const SignOutRequested());
      final onlineSignOut = await bloc.stream.firstWhere(
        (x) => x.status == AuthSessionStatus.signedOut,
      );
      expect(onlineSignOut.message, isNull);
      expect(s.repository.lastSignOutLeftUnsyncedChanges, isFalse);
      s.repository.dispose();
    });

    test('signs out when waiting fails', () async {
      final s = _setUp(
        waitForPendingWrites: () => Future.error(StateError('user changed')),
      );
      s.auth.googleOutcome = _returningGoogle;
      await s.repository.initialize();
      await s.repository.signInWithGoogle();

      await s.repository.signOut();

      expect(s.auth.signOuts, 1);
      expect(s.repository.currentUser, isNull);
      s.repository.dispose();
    });
  });

  // Phase 7 (part A): client-side account deletion.
  group('FirebaseAuthRepository: account deletion', () {
    test('the confirmation method follows the account provider', () async {
      final s = _setUp();
      await s.repository.initialize();
      expect(s.repository.reauthMethod, isNull, reason: 'signed out');

      await _signUpMaya(s.repository);
      expect(s.repository.reauthMethod, ReauthMethod.password);

      s.auth.providerIds = const ['google.com'];
      expect(s.repository.reauthMethod, ReauthMethod.google);
      s.repository.dispose();
    });

    test('re-authentication checks the password or asks Google', () async {
      final s = _setUp();
      await s.repository.initialize();
      await _signUpMaya(s.repository);

      await expectLater(
        s.repository.reauthenticate(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.invalidCredentials,
          ),
        ),
        reason: 'a password account needs the password',
      );
      await expectLater(
        s.repository.reauthenticate(password: 'wrong'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.invalidCredentials,
          ),
        ),
      );
      await s.repository.reauthenticate(password: 'Password1');

      s.auth.providerIds = const ['google.com'];
      await s.repository.reauthenticate();
      expect(s.auth.reauths, ['password', 'google']);
      s.repository.dispose();
    });

    test('deleting the account ends the session', () async {
      final s = _setUp();
      await s.repository.initialize();
      await _signUpMaya(s.repository);
      final signedOut = s.repository.userChanges.firstWhere((u) => u == null);

      await s.repository.deleteAccount();

      expect(s.auth.deletedAccounts, 1);
      expect(await signedOut, isNull);
      expect(s.repository.currentUser, isNull);
      expect(s.repository.currentScopeId, 'guest');
      s.repository.dispose();
    });

    test('an old sign-in must be confirmed again; the account stays', () async {
      final s = _setUp();
      await s.repository.initialize();
      await _signUpMaya(s.repository);
      s.auth.deleteError = FirebaseAuthErrorMapper.fromFirebaseCode(
        'requires-recent-login',
      );

      await expectLater(
        s.repository.deleteAccount(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.requiresRecentLogin,
          ),
        ),
      );
      expect(s.auth.deletedAccounts, 0);
      expect(s.repository.currentUser, isNotNull);
      s.repository.dispose();
    });

    test('DeleteAccount: data first, the account last; a failed last step '
        'is retried after confirming again', () async {
      final s = _setUp();
      await s.repository.initialize();
      await _signUpMaya(s.repository);
      final uid = s.repository.currentScopeId;
      final remote = FakeAccountDataRemote();
      final profile = InMemoryProfileRepository(
        store: s.store,
        authRepository: s.repository,
        accountDataRemote: remote,
      );
      addTearDown(profile.dispose);
      await s.store.setString('ai_chat_v1_$uid', '[]');
      final deleteAccount = DeleteAccount(
        authRepository: s.repository,
        profileRepository: profile,
      );
      s.auth.deleteError = FirebaseAuthErrorMapper.fromFirebaseCode(
        'requires-recent-login',
      );

      await expectLater(
        deleteAccount(password: 'Password1'),
        throwsA(isA<AuthException>()),
      );
      // The data is gone, the account is kept, and the deletion is pending.
      expect(remote.deleted, [uid]);
      expect(await s.store.getString('ai_chat_v1_$uid'), isNull);
      expect(s.repository.currentUser, isNotNull);
      expect(await profile.pendingAccountDeletion(), uid);

      s.auth.deleteError = null;
      await deleteAccount(password: 'Password1');

      expect(s.auth.deletedAccounts, 1);
      expect(s.repository.currentUser, isNull);
      expect(await profile.pendingAccountDeletion(), isNull);
      s.repository.dispose();
    });
  });

  group('FirebaseAuthRepository: ID token for protected services', () {
    test('a signed-in account gets its token; signed out gets none', () async {
      final s = _setUp();
      expect(await s.repository.getIdToken(), isNull);

      await _signUpMaya(s.repository);
      expect(await s.repository.getIdToken(), 'test-token');

      s.auth.idToken = null;
      expect(await s.repository.getIdToken(), isNull);

      await s.repository.signOut();
      expect(await s.repository.getIdToken(), isNull);
      s.repository.dispose();
    });
  });
}
