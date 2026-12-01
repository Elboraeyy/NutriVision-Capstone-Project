import 'local_key_value_store.dart';

/// One-time removal of per-user data that used to be stored on the device
/// and now lives in Firestore (docs/user-data-architecture.md, section 10;
/// owner decision: fresh start, no upload of old local data).
///
/// Removed, for every account scope (Firebase UIDs and `guest`):
/// - `u:<scope>:saved_recipes_v1`, `u:<scope>:onboarding_profile_v1`,
///   `u:<scope>:logged_meals_v1`, `u:<scope>:water_tracker_consumed_ml`,
///   `u:<scope>:water_tracker_goal_ml`, `u:<scope>:water_tracker_date`
/// - `favorite_foods_v1_<scope>`, `profile_settings_v1_<scope>`,
///   `meal_plans_v1_<scope>`
///
/// Before removing the old settings, the device's notification permission is
/// copied to [devicePushPermissionKey] when that key is not set yet.
///
/// Kept: everything else, including `ai_chat_v1_*` (AI chat stays on the
/// device), `auth.*`, `device.*`, `migrations.*`, and unknown keys.
class FirestoreFreshStartCleanup {
  const FirestoreFreshStartCleanup(this._store);

  final LocalKeyValueStore _store;

  /// Set after a successful run so the cleanup happens once per install.
  static const doneKey = 'migrations.firestore_fresh_start_v1';

  /// Device-wide notification permission (see `SettingsPreferencesSection`).
  static const devicePushPermissionKey = 'device.push_permission_status';

  static const _scopedSuffixes = [
    'saved_recipes_v1',
    'onboarding_profile_v1',
    'logged_meals_v1',
    'water_tracker_consumed_ml',
    'water_tracker_goal_ml',
    'water_tracker_date',
  ];

  static const _scopedPrefixes = [
    'favorite_foods_v1_',
    'profile_settings_v1_',
    'meal_plans_v1_',
  ];

  static final _userScopedKey = RegExp(r'^u:[^:]+:(.+)$');

  /// Whether [key] holds per-user data that moved to Firestore.
  static bool isObsoleteKey(String key) {
    final scoped = _userScopedKey.firstMatch(key);
    if (scoped != null) return _scopedSuffixes.contains(scoped.group(1));
    return _scopedPrefixes.any(
      (prefix) => key.startsWith(prefix) && key.length > prefix.length,
    );
  }

  /// Removes the obsolete keys once. Returns the removed keys.
  Future<Set<String>> run() async {
    if (await _store.getBool(doneKey) == true) return const {};
    final keys = await _store.getKeys();
    await _keepPushPermission(keys);
    final removed = keys.where(isObsoleteKey).toSet();
    for (final key in removed) {
      await _store.remove(key);
    }
    await _store.setBool(doneKey, true);
    return removed;
  }

  Future<void> _keepPushPermission(Set<String> keys) async {
    if (await _store.getString(devicePushPermissionKey) != null) return;
    for (final key in keys.where((k) => k.startsWith('profile_settings_v1_'))) {
      final raw = await _store.getString(key);
      final status = _pushStatusIn(raw);
      if (status != null) {
        await _store.setString(devicePushPermissionKey, status);
        return;
      }
    }
  }

  static final _pushStatus = RegExp(r'"pushPermissionStatus"\s*:\s*"([^"]+)"');

  static String? _pushStatusIn(String? raw) =>
      raw == null ? null : _pushStatus.firstMatch(raw)?.group(1);
}
