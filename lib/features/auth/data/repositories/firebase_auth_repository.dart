import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/storage/local_key_value_store.dart';
import '../../domain/entities/auth_exception.dart';
import '../../domain/entities/auth_sign_in_result.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/entities/reauth_method.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/firebase_auth_remote_data_source.dart';
import '../datasources/user_profile_remote_data_source.dart';
import '../models/auth_account_model.dart';
import '../models/user_profile_document.dart';
import 'user_profile_sync.dart';

/// Production [AuthRepository] backed by Firebase Authentication, with the
/// user's profile document kept in Firestore (`users/{uid}`).
///
/// - The Firebase UID is the user id and the scope for per-user local data.
/// - Firebase persists and restores the session; only the device-level
///   "welcome seen" flag and pending work are stored locally.
/// - A restored session is checked with the server in the background
///   ([revalidateSession]); a disabled or deleted account is signed out.
/// - Profile writes run in the background ([UserProfileSync]) and never
///   block or fail a sign-in.
/// - A Google account without recorded terms acceptance (a new account, or
///   a returning one whose profile has no `termsAcceptedAt`) stays pending
///   until the user accepts or declines. Declining removes a new account and
///   only signs out a returning one. A pending account left by closing the
///   app is handled the same way on the next start.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required FirebaseAuthRemoteDataSource authDataSource,
    required UserProfileRemoteDataSource profileDataSource,
    required LocalKeyValueStore store,
    this.restoreTimeout = const Duration(seconds: 10),
    this.revalidateInterval = const Duration(minutes: 5),
    this.termsCheckTimeout = const Duration(seconds: 8),
    Duration profileWriteTimeout = const Duration(seconds: 15),
    List<Duration>? profileRetryDelays,
    DateTime Function()? clock,
    Future<void> Function()? waitForPendingWrites,
    this.pendingWritesTimeout = const Duration(seconds: 3),
  }) : _auth = authDataSource,
       _profiles = profileDataSource,
       _store = store,
       _clock = clock ?? DateTime.now,
       _waitForPendingWrites = waitForPendingWrites,
       _profileSync = UserProfileSync(
         remote: profileDataSource,
         store: store,
         writeTimeout: profileWriteTimeout,
         retryDelays: profileRetryDelays ?? UserProfileSync.defaultRetryDelays,
       ) {
    _accountSub = _auth.accountChanges().listen(_onAccountChanged);
  }

  static const _seenWelcomeKey = 'auth.seen_welcome';

  /// UID of a Google account waiting for the user to accept the terms.
  static const pendingTermsKey = 'auth.pending_terms_uid';

  /// Whether the pending account was created by that sign-in. Missing means
  /// new (the only kind stored before this key existed).
  static const pendingTermsNewKey = 'auth.pending_terms_new';

  /// Errors from [FirebaseAuthRemoteDataSource.reloadCurrentAccount] that
  /// mean the session can no longer be used.
  static const _sessionEndingCodes = {
    AuthErrorCode.userDisabled,
    AuthErrorCode.invalidCredentials,
    AuthErrorCode.sessionExpired,
  };

  final FirebaseAuthRemoteDataSource _auth;
  final UserProfileRemoteDataSource _profiles;
  final LocalKeyValueStore _store;
  final UserProfileSync _profileSync;
  final DateTime Function() _clock;
  final Duration restoreTimeout;

  /// Completes when the account's queued data writes reached the server
  /// (Firestore's `waitForPendingWrites`); called before signing out.
  final Future<void> Function()? _waitForPendingWrites;

  /// Longest wait for [_waitForPendingWrites] when signing out.
  final Duration pendingWritesTimeout;

  /// Shortest time between two server checks of the session.
  final Duration revalidateInterval;

  /// Longest wait for the terms check of a returning Google account.
  final Duration termsCheckTimeout;

  final StreamController<AuthUser?> _userController =
      StreamController<AuthUser?>.broadcast();
  StreamSubscription<AuthAccountModel?>? _accountSub;
  AuthUser? _currentUser;
  AuthAccountModel? _pendingRegistration;
  bool _pendingIsNew = true;
  bool _hasSeenWelcome = false;
  bool _initialized = false;
  DateTime? _lastRevalidation;
  Future<void>? _revalidating;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  String get currentScopeId => _currentUser?.id ?? 'guest';

  @override
  bool get hasSeenWelcome => _hasSeenWelcome;

  @override
  Stream<AuthUser?> get userChanges => _userController.stream;

  /// Completes when background profile writes are idle (for tests).
  @visibleForTesting
  Future<void> get profileSyncIdle => _profileSync.idle;

  /// Completes when a background session check is done (for tests).
  @visibleForTesting
  Future<void> get revalidationIdle => _revalidating ?? Future<void>.value();

  /// Session changes from Firebase (restore, sign-out elsewhere, token
  /// revocation). Changes for the same account are ignored so the richer
  /// data set by the sign-in methods (for example the new display name) is
  /// kept.
  void _onAccountChanged(AuthAccountModel? account) {
    final user = account?.toDomain();
    if (user?.id == _currentUser?.id) return;
    _setUser(user);
  }

  void _setUser(AuthUser? user) {
    final changed = user?.id != _currentUser?.id;
    if (user != null) _endingByDeletion = false;
    _currentUser = user;
    if (changed && !_userController.isClosed) _userController.add(user);
  }

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _hasSeenWelcome = await _store.getBool(_seenWelcomeKey) ?? false;
    await _profileSync.restore();

    // Firebase emits the restored session as the first event.
    var restored = await _auth.accountChanges().first.timeout(
      restoreTimeout,
      onTimeout: () => _auth.currentAccount,
    );

    final pendingUid = await _store.getString(pendingTermsKey);
    if (pendingUid != null) {
      if (restored?.uid == pendingUid) {
        // The app closed before the terms were accepted: the sign-in never
        // completed. A new account is removed; a returning one is only
        // signed out.
        final isNew = await _store.getBool(pendingTermsNewKey) ?? true;
        if (isNew) {
          await _removePendingAccount(pendingUid);
        } else {
          await _signOutPendingAccount();
        }
        restored = null;
      } else {
        await _clearPendingKeys();
      }
    }

    final user = restored?.toDomain();
    if (user?.id != _currentUser?.id) _currentUser = user;
    _initialized = true;
    if (user != null) _profileSync.flush(user.id);
    if (!_userController.isClosed) _userController.add(_currentUser);
    // The restored session comes from the device; confirm it with the
    // server without delaying startup.
    if (user != null) unawaited(revalidateSession());
  }

  @override
  Future<void> markWelcomeSeen() async {
    _hasSeenWelcome = true;
    await _store.setBool(_seenWelcomeKey, true);
  }

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final account = await _auth.signUpWithEmail(
      name: name,
      email: email,
      password: password,
    );
    // The Sign Up form requires the terms checkbox.
    final user = await _completeSignIn(account, termsAccepted: true);
    // Soft email verification: the link is sent in the background and a
    // failure never fails sign-up (Privacy & data management can resend it).
    unawaited(sendEmailVerification().catchError((Object _) {}));
    return user;
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    final account = await _auth.signInWithEmail(
      email: email,
      password: password,
    );
    return _completeSignIn(account);
  }

  @override
  Future<AuthSignInResult> signInWithGoogle({
    bool termsAccepted = false,
  }) async {
    final outcome = await _auth.signInWithGoogle();
    final account = outcome.account;
    if (!termsAccepted) {
      // Firebase has already signed the account in. Record it as pending
      // (with whether it is new) before the terms check, which can take up
      // to [termsCheckTimeout]: if the app closes meanwhile, the next start
      // ends this sign-in instead of restoring a session that skipped the
      // terms, and removes the account only when it is new.
      await _store.setString(pendingTermsKey, account.uid);
      await _store.setBool(pendingTermsNewKey, outcome.isNewUser);
    }
    if (!termsAccepted &&
        (outcome.isNewUser || !await _hasAcceptedTerms(account.uid))) {
      _pendingRegistration = account;
      _pendingIsNew = outcome.isNewUser;
      final user = account.toDomain();
      _setUser(user);
      return AuthSignInResult(
        user: user,
        isNewUser: outcome.isNewUser,
        requiresTermsAcceptance: true,
      );
    }
    // Acceptance confirmed: the sign-in is no longer pending.
    if (!termsAccepted) await _clearPendingKeys();
    // termsAccepted: the user ticked the terms on this screen (Sign Up). A
    // returning account only gains `termsAcceptedAt` if it is missing.
    final user = await _completeSignIn(account, termsAccepted: termsAccepted);
    return AuthSignInResult(user: user, isNewUser: outcome.isNewUser);
  }

  /// Whether a returning account's acceptance of the terms is recorded.
  ///
  /// When it cannot be confirmed (offline, timeout, rejected read), the
  /// answer is false so the user is asked again: accepting twice is
  /// harmless because `termsAcceptedAt` is only written when missing.
  Future<bool> _hasAcceptedTerms(String uid) async {
    if (_profileSync.hasPendingTermsAcceptance(uid)) return true;
    try {
      return await _profiles.hasAcceptedTerms(uid).timeout(termsCheckTimeout);
    } on Object catch (error) {
      debugPrint('Terms check failed (${error.runtimeType}); asking again.');
      return false;
    }
  }

  @override
  Future<AuthUser> acceptTerms() async {
    final pending = _pendingRegistration;
    if (pending == null) {
      throw const AuthException(
        'There is no new account waiting. Please sign in again.',
        code: AuthErrorCode.unknown,
      );
    }
    _pendingRegistration = null;
    await _clearPendingKeys();
    return _completeSignIn(pending, termsAccepted: true);
  }

  @override
  Future<void> declineTerms() async {
    final pending = _pendingRegistration;
    final isNew = _pendingIsNew;
    _pendingRegistration = null;
    if (pending == null) {
      await _clearPendingKeys();
    } else if (isNew) {
      await _removePendingAccount(pending.uid);
    } else {
      // An existing account is never deleted.
      await _signOutPendingAccount();
    }
    _setUser(null);
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    if (email.trim().isEmpty) {
      throw const AuthException(
        'Please enter your registered email address.',
        code: AuthErrorCode.invalidEmail,
      );
    }
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on AuthException catch (error) {
      // "No account for this email" is reported as success, so the
      // response never reveals whether an email is registered.
      if (error.code == AuthErrorCode.invalidCredentials) return;
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    final synced = await _flushPendingWrites();
    _profileSync.pause();
    try {
      await _auth.signOut();
    } on Object {
      // Still signed in: resume the paused profile writes.
      final user = _currentUser;
      if (user != null) _profileSync.flush(user.id);
      rethrow;
    }
    _lastSignOutLeftUnsyncedChanges = !synced;
    _pendingRegistration = null;
    _setUser(null);
  }

  bool _lastSignOutLeftUnsyncedChanges = false;

  @override
  bool get lastSignOutLeftUnsyncedChanges => _lastSignOutLeftUnsyncedChanges;

  /// Waits up to [pendingWritesTimeout] for this account's queued data writes
  /// to reach the server, and tells whether they did. Writes still queued
  /// after that (for example while offline) stay on this device in the
  /// account's own queue and are sent the next time it signs in here; this
  /// never blocks sign-out longer than the timeout and ignores errors.
  Future<bool> _flushPendingWrites() async {
    final wait = _waitForPendingWrites;
    if (wait == null) return true;
    try {
      await wait().timeout(pendingWritesTimeout);
      return true;
    } on Object {
      // Timed out or failed: sign out anyway.
      return false;
    }
  }

  @override
  Future<void> revalidateSession() {
    final user = _currentUser;
    if (user == null || _pendingRegistration != null) {
      return Future<void>.value();
    }
    // Back in the foreground (possibly online again): retry profile writes
    // whose temporary-failure retries ran out.
    _profileSync.flush(user.id);
    final running = _revalidating;
    if (running != null) return running;
    final last = _lastRevalidation;
    if (last != null && _clock().difference(last) < revalidateInterval) {
      return Future<void>.value();
    }
    _lastRevalidation = _clock();
    final check = _revalidate(user.id);
    _revalidating = check;
    return check.whenComplete(() {
      if (identical(_revalidating, check)) _revalidating = null;
    });
  }

  Future<void> _revalidate(String uid) async {
    try {
      await _auth.reloadCurrentAccount();
    } on AuthException catch (error) {
      if (!_sessionEndingCodes.contains(error.code)) return;
      // Signed out or switched account while the check ran.
      if (_currentUser?.id != uid) return;
      debugPrint('Session is no longer valid (${error.code.name}).');
      _profileSync.pause();
      try {
        await _auth.signOut();
      } on Object {
        // Firebase drops an invalid session itself; the app treats the
        // user as signed out either way.
      }
      _setUser(null);
    } on Object {
      // Unknown failure: keep the session; Firebase's own token refresh
      // still ends an invalid one.
    }
  }

  Future<AuthUser> _completeSignIn(
    AuthAccountModel account, {
    bool termsAccepted = false,
  }) async {
    final user = account.toDomain();
    _setUser(user);
    _hasSeenWelcome = true;
    await _store.setBool(_seenWelcomeKey, true);
    // Runs in the background; sign-in does not wait for Firestore.
    _profileSync.enqueue(
      UserProfileDocument(
        uid: account.uid,
        email: account.email?.trim() ?? '',
        fullName: account.displayName,
        photoUrl: account.photoUrl,
        termsAccepted: termsAccepted,
      ),
    );
    return user;
  }

  /// Deletes a just-created account whose registration was not completed,
  /// then makes sure the device is signed out.
  Future<void> _removePendingAccount(String uid) async {
    try {
      await _auth.deleteCurrentAccount();
    } on Object {
      // Deleting needs a recent sign-in; signing out below still ends it.
      // The account is then treated as returning and asked for the terms
      // at its next Google sign-in.
      debugPrint('Pending account could not be deleted; signing out.');
    }
    try {
      await _auth.signOut();
    } on Object {
      // Already signed out.
    }
    await _profileSync.discard(uid);
    await _clearPendingKeys();
  }

  /// Signs out a returning account that did not accept the terms. Its
  /// account and queued profile changes are kept.
  Future<void> _signOutPendingAccount() async {
    _profileSync.pause();
    try {
      await _auth.signOut();
    } on Object {
      // Already signed out.
    }
    await _clearPendingKeys();
  }

  Future<void> _clearPendingKeys() async {
    await _store.remove(pendingTermsKey);
    await _store.remove(pendingTermsNewKey);
  }

  // --- Account deletion ---------------------------------------------------

  @override
  ReauthMethod? get reauthMethod {
    if (_currentUser == null) return null;
    final providers = _auth.currentProviderIds;
    if (providers.contains('password')) return ReauthMethod.password;
    if (providers.contains('google.com')) return ReauthMethod.google;
    return null;
  }

  @override
  Future<void> reauthenticate({String? password}) async {
    if (_currentUser == null) {
      throw const AuthException(
        'Your session has expired. Please sign in again.',
        code: AuthErrorCode.sessionExpired,
      );
    }
    switch (reauthMethod) {
      case ReauthMethod.password:
        if (password == null || password.isEmpty) {
          throw const AuthException(
            'Enter your password to continue.',
            code: AuthErrorCode.invalidCredentials,
          );
        }
        await _auth.reauthenticateWithPassword(password);
      case ReauthMethod.google:
        await _auth.reauthenticateWithGoogle();
      case null:
        throw const AuthException(
          'This account cannot be confirmed on this device.',
          code: AuthErrorCode.unavailable,
        );
    }
  }

  @override
  Future<void> prepareAccountDeletion() async {
    final user = _currentUser;
    _profileSync.pause();
    if (user != null) await _profileSync.discard(user.id);
  }

  bool _endingByDeletion = false;

  @override
  bool get lastSessionEndWasAccountDeletion => _endingByDeletion;

  // --- Email verification (soft) ------------------------------------------

  @override
  bool get emailNeedsVerification =>
      reauthMethod == ReauthMethod.password && !_auth.isCurrentEmailVerified;

  @override
  Future<void> sendEmailVerification() async {
    if (!emailNeedsVerification) return;
    await _auth.sendEmailVerification();
  }

  @override
  Future<String?> getIdToken() async =>
      _currentUser == null ? null : _auth.getIdToken();

  @override
  Future<bool> refreshEmailVerification() async {
    if (!emailNeedsVerification) return false;
    try {
      await _auth.reloadEmailVerified();
    } on AuthException {
      // Offline or a temporary error: keep the last known status.
    }
    return emailNeedsVerification;
  }

  @override
  Future<void> deleteAccount() async {
    final user = _currentUser;
    if (user == null) return;
    // Set before deleting: Firebase may report the ended session before the
    // call returns.
    _endingByDeletion = true;
    try {
      // Throws requiresRecentLogin when the sign-in is too old.
      await _auth.deleteCurrentAccount();
    } on Object {
      _endingByDeletion = false;
      rethrow;
    }
    // The account is gone: clear its queued work and the cached Google
    // account; Firebase has already ended the session.
    await _profileSync.discard(user.id);
    await _clearPendingKeys();
    _pendingRegistration = null;
    try {
      await _auth.signOut();
    } on Object {
      // Already signed out.
    }
    _setUser(null);
  }

  void dispose() {
    _accountSub?.cancel();
    _userController.close();
  }
}
