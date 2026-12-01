import 'local_key_value_store.dart';

/// One-time removal of data left by the old on-device account system, which
/// was replaced by Firebase Authentication (owner decision, 2026-11-30:
/// start fresh, no migration).
///
/// Removed:
/// - The local account records and session: [legacyAuthKeys] (these held a
///   password checksum).
/// - Per-user data stored under an old account id. Old ids were the
///   lowercased email, so only scopes containing `@` match; Firebase UIDs and
///   the `guest` scope never contain `@` and are kept:
///   - `u:<email>:…` (onboarding profile, logged meals, saved recipes, water)
///   - `meal_plans_v1_<email>`, `ai_chat_v1_<email>`,
///     `profile_settings_v1_<email>`, `favorite_foods_v1_<email>`
///
/// Kept: everything else, including `auth.seen_welcome`, Firebase-scoped and
/// guest data, and all non-account keys. Supabase is not touched.
class LegacyAccountDataCleanup {
  const LegacyAccountDataCleanup(this._store);

  final LocalKeyValueStore _store;

  /// Set after a successful run so the cleanup happens once per install.
  static const doneKey = 'migrations.legacy_account_cleanup_v1';

  static const legacyAuthKeys = {
    'auth.accounts_v1',
    'auth.signed_in',
    'auth.user_id',
    'auth.user_name',
    'auth.user_email',
  };

  static const _scopedPrefixes = [
    'meal_plans_v1_',
    'ai_chat_v1_',
    'profile_settings_v1_',
    'favorite_foods_v1_',
  ];

  static final _userScopedKey = RegExp(r'^u:([^:]*):');

  /// Whether [key] belongs to the old account system.
  static bool isLegacyKey(String key) {
    if (legacyAuthKeys.contains(key)) return true;
    final scoped = _userScopedKey.firstMatch(key);
    if (scoped != null) return _isLegacyScope(scoped.group(1)!);
    for (final prefix in _scopedPrefixes) {
      if (key.startsWith(prefix)) {
        return _isLegacyScope(key.substring(prefix.length));
      }
    }
    return false;
  }

  static bool _isLegacyScope(String scope) => scope.contains('@');

  /// Removes legacy keys once. Returns the removed keys (for logging/tests).
  Future<Set<String>> run() async {
    if (await _store.getBool(doneKey) == true) return const {};
    final removed = (await _store.getKeys()).where(isLegacyKey).toSet();
    for (final key in removed) {
      await _store.remove(key);
    }
    await _store.setBool(doneKey, true);
    return removed;
  }
}
