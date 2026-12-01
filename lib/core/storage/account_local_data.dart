import 'local_key_value_store.dart';

/// The device keys that belong to one account, for deleting them with the
/// account (docs/user-data-architecture.md, section 9).
///
/// Matched: `u:<uid>:…` (onboarding, meals, saved recipes, water) and
/// `ai_chat_v1_<uid>`, `meal_plans_v1_<uid>`, `profile_settings_v1_<uid>`,
/// `favorite_foods_v1_<uid>`. Kept: every other key, including device-wide
/// ones (`auth.*`, `device.*`, `migrations.*`) and other accounts' data.
abstract final class AccountLocalData {
  static const _scopedPrefixes = [
    'ai_chat_v1_',
    'meal_plans_v1_',
    'profile_settings_v1_',
    'favorite_foods_v1_',
  ];

  /// Whether [key] belongs to the account [uid].
  static bool belongsTo(String key, String uid) {
    if (uid.isEmpty) return false;
    if (key.startsWith('u:$uid:')) return true;
    return _scopedPrefixes.any((prefix) => key == '$prefix$uid');
  }

  /// Removes every key of [uid] from [store]; returns the removed keys.
  static Future<Set<String>> remove(
    LocalKeyValueStore store,
    String uid,
  ) async {
    final keys = (await store.getKeys())
        .where((key) => belongsTo(key, uid))
        .toSet();
    for (final key in keys) {
      await store.remove(key);
    }
    return keys;
  }
}
