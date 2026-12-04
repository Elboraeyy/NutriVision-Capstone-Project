import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/auth_exception.dart';
import '../../domain/entities/auth_sign_in_result.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/entities/reauth_method.dart';
import '../../domain/repositories/auth_repository.dart';

/// In-memory [AuthRepository] for tests and for running the app without
/// Firebase. Production uses `FirebaseAuthRepository`.
///
/// Accounts and the session live only in memory for the lifetime of this
/// object; nothing about accounts or passwords is written to the device.
/// Only the device-level "welcome seen" flag is persisted.
class InMemoryAuthRepository implements AuthRepository {
  static const _seenWelcomeKey = 'auth.seen_welcome';

  AuthUser? _currentUser;
  SharedPreferences? _preferences;
  bool _hasSeenWelcome = false;
  bool _initialized = false;

  /// email → {name, digest}; memory only.
  final Map<String, Map<String, String>> _accounts = {};
  final StreamController<AuthUser?> _userController =
      StreamController<AuthUser?>.broadcast();

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Future<AuthUser> updateName(String name) async {
    final user = _currentUser;
    if (user == null) {
      throw const AuthException('Sign in to change your name.');
    }
    _currentUser = AuthUser(
      id: user.id,
      name: name,
      email: user.email,
      photoUrl: user.photoUrl,
    );
    _userController.add(_currentUser);
    return _currentUser!;
  }

  @override
  String get currentScopeId => _currentUser?.id ?? 'guest';

  @override
  bool get hasSeenWelcome => _hasSeenWelcome;

  @override
  Stream<AuthUser?> get userChanges => _userController.stream;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _preferences = await _loadPreferences();
    _hasSeenWelcome = _preferences?.getBool(_seenWelcomeKey) ?? false;
    _initialized = true;
    _userController.add(_currentUser);
  }

  @override
  Future<void> markWelcomeSeen() async {
    _hasSeenWelcome = true;
    final preferences = _preferences ??= await _loadPreferences();
    await preferences?.setBool(_seenWelcomeKey, true);
  }

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final trimmedName = name.trim();
    _accounts[normalizedEmail] = {
      'name': trimmedName,
      'digest': _hashPassword(normalizedEmail, password),
    };
    return _startSession(normalizedEmail, trimmedName);
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final existing = _accounts[normalizedEmail];

    if (existing != null &&
        existing['digest'] != _hashPassword(normalizedEmail, password)) {
      throw const AuthException(
        'Incorrect email or password.',
        code: AuthErrorCode.invalidCredentials,
      );
    }

    final storedName = existing?['name']?.trim();
    final displayName = (storedName != null && storedName.isNotEmpty)
        ? storedName
        : _deriveNameFromEmail(normalizedEmail);

    // Unknown emails get a local account, which keeps widget tests simple.
    _accounts[normalizedEmail] ??= {
      'name': displayName,
      'digest': _hashPassword(normalizedEmail, password),
    };
    return _startSession(normalizedEmail, displayName);
  }

  /// Google is only available through Firebase.
  @override
  Future<AuthSignInResult> signInWithGoogle({bool termsAccepted = false}) =>
      throw const AuthException(
        'Google sign-in is not available in this build.',
        code: AuthErrorCode.unavailable,
      );

  @override
  Future<AuthUser> acceptTerms() => throw const AuthException(
    'There is no new account waiting. Please sign in again.',
    code: AuthErrorCode.unknown,
  );

  @override
  Future<void> declineTerms() async {}

  /// Local accounts have no mailbox; this only validates the address the way
  /// the Firebase flow does.
  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    await initialize();
    if (email.trim().isEmpty) {
      throw const AuthException(
        'Please enter your registered email address.',
        code: AuthErrorCode.invalidEmail,
      );
    }
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _userController.add(null);
  }

  /// Nothing is sent to a server, so nothing is left unsynced.
  @override
  bool get lastSignOutLeftUnsyncedChanges => false;

  /// Local accounts cannot be disabled remotely.
  @override
  Future<void> revalidateSession() async {}

  /// Local accounts always use a password.
  @override
  ReauthMethod? get reauthMethod =>
      _currentUser == null ? null : ReauthMethod.password;

  @override
  Future<void> reauthenticate({String? password}) async {
    final user = _currentUser;
    if (user == null) {
      throw const AuthException(
        'Your session has expired. Please sign in again.',
        code: AuthErrorCode.sessionExpired,
      );
    }
    final digest = _accounts[user.email]?['digest'];
    if (password == null || _hashPassword(user.email, password) != digest) {
      throw const AuthException(
        'Incorrect email or password.',
        code: AuthErrorCode.invalidCredentials,
      );
    }
  }

  @override
  Future<void> prepareAccountDeletion() async {}

  bool _endingByDeletion = false;

  @override
  bool get lastSessionEndWasAccountDeletion => _endingByDeletion;

  /// Local test accounts have no server token.
  @override
  Future<String?> getIdToken() async => null;

  @override
  Future<void> deleteAccount() async {
    final user = _currentUser;
    if (user == null) return;
    _accounts.remove(user.email);
    _endingByDeletion = true;
    await signOut();
  }

  Future<AuthUser> _startSession(String email, String name) async {
    _endingByDeletion = false;
    _currentUser = AuthUser(id: email, name: name, email: email);
    await markWelcomeSeen();
    _userController.add(_currentUser);
    return _currentUser!;
  }

  String _hashPassword(String email, String password) {
    // Memory-only check so the test accounts reject a wrong password.
    var hash = 0x811c9dc5;
    for (final unit in '$email::$password'.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  String _deriveNameFromEmail(String email) {
    final local = email.split('@').first.trim();
    if (local.isEmpty) return 'Friend';
    final parts = local
        .split(RegExp(r'[._-]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => p[0].toUpperCase() + (p.length > 1 ? p.substring(1) : ''));
    final joined = parts.join(' ').trim();
    return joined.isEmpty ? 'Friend' : joined;
  }

  Future<SharedPreferences?> _loadPreferences() async {
    try {
      return await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 2),
      );
    } catch (_) {
      return null;
    }
  }
}
