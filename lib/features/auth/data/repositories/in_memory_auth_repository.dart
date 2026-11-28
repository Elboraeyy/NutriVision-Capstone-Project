import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';

/// Local session-persisting implementation of [AuthRepository].
///
/// Stores session state and registered local profiles in [SharedPreferences]
/// until a remote authentication backend is connected.
class InMemoryAuthRepository implements AuthRepository {
  static const _seenWelcomeKey = 'auth.seen_welcome';
  static const _signedInKey = 'auth.signed_in';
  static const _userIdKey = 'auth.user_id';
  static const _userNameKey = 'auth.user_name';
  static const _userEmailKey = 'auth.user_email';
  static const _accountsKey = 'auth.accounts_v1';

  AuthUser? _currentUser;
  SharedPreferences? _preferences;
  bool _hasSeenWelcome = false;
  bool _initialized = false;
  final Map<String, Map<String, String>> _memoryAccounts = {};
  final StreamController<AuthUser?> _userController =
      StreamController<AuthUser?>.broadcast();

  @override
  AuthUser? get currentUser => _currentUser;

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
    if (_preferences != null) {
      _hasSeenWelcome = _preferences!.getBool(_seenWelcomeKey) ?? false;
      final isSignedIn = _preferences!.getBool(_signedInKey) ?? false;
      final id = _preferences!.getString(_userIdKey);
      final name = _preferences!.getString(_userNameKey);
      final email = _preferences!.getString(_userEmailKey);

      if (isSignedIn && id != null && name != null && email != null) {
        _currentUser = AuthUser(id: id, name: name, email: email);
      }
    }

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
    final accounts = await _loadAccounts();
    accounts[normalizedEmail] = {
      'id': normalizedEmail,
      'name': trimmedName,
      'email': normalizedEmail,
      'digest': _hashPassword(normalizedEmail, password),
    };
    await _saveAccounts(accounts);

    _currentUser = AuthUser(
      id: normalizedEmail,
      name: trimmedName,
      email: normalizedEmail,
    );
    await _persistCurrentUser();
    _userController.add(_currentUser);
    return _currentUser!;
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final accounts = await _loadAccounts();
    final existing = accounts[normalizedEmail];

    if (existing != null) {
      final expectedDigest = existing['digest'];
      final actualDigest = _hashPassword(normalizedEmail, password);
      if (expectedDigest != null && expectedDigest != actualDigest) {
        throw Exception('Incorrect email or password.');
      }
    }

    final storedName = existing?['name']?.trim();
    final displayName = (storedName != null && storedName.isNotEmpty)
        ? storedName
        : _deriveNameFromEmail(normalizedEmail);

    if (existing == null) {
      accounts[normalizedEmail] = {
        'id': normalizedEmail,
        'name': displayName,
        'email': normalizedEmail,
        'digest': _hashPassword(normalizedEmail, password),
      };
      await _saveAccounts(accounts);
    }

    _currentUser = AuthUser(
      id: normalizedEmail,
      name: displayName,
      email: normalizedEmail,
    );
    await _persistCurrentUser();
    _userController.add(_currentUser);
    return _currentUser!;
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String newPassword,
  }) async {
    await initialize();
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      throw Exception('Please enter your registered email address.');
    }
    if (newPassword.length < 8) {
      throw Exception('New password must be at least 8 characters.');
    }
    final accounts = await _loadAccounts();
    final existing = accounts[normalizedEmail];
    if (existing == null) {
      throw Exception('No account found with that email address.');
    }
    accounts[normalizedEmail] = {
      ...existing,
      'digest': _hashPassword(normalizedEmail, newPassword),
    };
    await _saveAccounts(accounts);
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    final preferences = _preferences ??= await _loadPreferences();
    await preferences?.setBool(_signedInKey, false);
    await preferences?.remove(_userIdKey);
    await preferences?.remove(_userNameKey);
    await preferences?.remove(_userEmailKey);
    _userController.add(null);
  }

  Future<void> _persistCurrentUser() async {
    final user = _currentUser;
    if (user == null) return;

    final preferences = _preferences ??= await _loadPreferences();
    await preferences?.setBool(_signedInKey, true);
    await preferences?.setString(_userIdKey, user.id);
    await preferences?.setString(_userNameKey, user.name);
    await preferences?.setString(_userEmailKey, user.email);
    await preferences?.setBool(_seenWelcomeKey, true);
    _hasSeenWelcome = true;
  }

  Future<Map<String, Map<String, String>>> _loadAccounts() async {
    final preferences = _preferences ??= await _loadPreferences();
    final raw = preferences?.getString(_accountsKey);
    if (raw == null || raw.isEmpty) {
      return Map<String, Map<String, String>>.from(
        _memoryAccounts.map((k, v) => MapEntry(k, Map<String, String>.from(v))),
      );
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final result = <String, Map<String, String>>{};
        decoded.forEach((key, value) {
          if (value is Map) {
            result[key] = value.map(
              (k, v) => MapEntry(k.toString(), v.toString()),
            );
          }
        });
        return result;
      }
    } catch (_) {}
    return {};
  }

  Future<void> _saveAccounts(Map<String, Map<String, String>> accounts) async {
    _memoryAccounts
      ..clear()
      ..addAll(accounts);
    final preferences = _preferences ??= await _loadPreferences();
    await preferences?.setString(_accountsKey, jsonEncode(accounts));
  }

  String _hashPassword(String email, String password) {
    // Simple deterministic local checksum so plain passwords are not stored raw.
    var hash = 0x811c9dc5;
    final input = '$email::$password';
    for (final unit in input.codeUnits) {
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
