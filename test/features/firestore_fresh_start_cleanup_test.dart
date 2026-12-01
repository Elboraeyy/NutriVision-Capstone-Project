import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/firestore_fresh_start_cleanup.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/profile/data/models/settings_preferences_section.dart';

/// D7 of docs/user-data-architecture.md: the old device copies of per-user
/// data are removed once; nothing still in use is touched.
void main() {
  const obsolete = [
    'u:uid-1:saved_recipes_v1',
    'u:uid-1:onboarding_profile_v1',
    'u:uid-1:logged_meals_v1',
    'u:uid-1:water_tracker_consumed_ml',
    'u:uid-1:water_tracker_goal_ml',
    'u:uid-1:water_tracker_date',
    'u:guest:logged_meals_v1',
    'favorite_foods_v1_uid-1',
    'profile_settings_v1_uid-1',
    'meal_plans_v1_uid-1',
    'meal_plans_v1_guest',
  ];
  const kept = [
    'ai_chat_v1_uid-1',
    'auth.seen_welcome',
    'auth.pending_profile_sync_v1',
    'device.something',
    'migrations.legacy_account_cleanup_v1',
    'account.pending_deletion_uid',
    'u:uid-1:something_new_v1',
    'favorite_foods_v1_',
    'other.key',
  ];

  Future<InMemoryKeyValueStore> seeded() async {
    final store = InMemoryKeyValueStore();
    for (final key in [...obsolete, ...kept]) {
      await store.setString(key, '[]');
    }
    await store.setString(
      'profile_settings_v1_uid-1',
      jsonEncode({'pushPermissionStatus': 'granted', 'mealReminders': true}),
    );
    return store;
  }

  test('removes exactly the per-user keys that moved to Firestore', () async {
    final store = await seeded();

    final removed = await FirestoreFreshStartCleanup(store).run();

    expect(removed, obsolete.toSet());
    expect(await store.getKeys(), {
      ...kept,
      FirestoreFreshStartCleanup.doneKey,
      FirestoreFreshStartCleanup.devicePushPermissionKey,
    });
  });

  test('keeps the notification permission on the device', () async {
    final store = await seeded();

    await FirestoreFreshStartCleanup(store).run();

    expect(
      await store.getString(FirestoreFreshStartCleanup.devicePushPermissionKey),
      'granted',
    );
    expect(
      FirestoreFreshStartCleanup.devicePushPermissionKey,
      SettingsPreferencesSection.pushPermissionKey,
    );
  });

  test('an existing device permission is not replaced', () async {
    final store = await seeded();
    await store.setString(
      FirestoreFreshStartCleanup.devicePushPermissionKey,
      'denied',
    );

    await FirestoreFreshStartCleanup(store).run();

    expect(
      await store.getString(FirestoreFreshStartCleanup.devicePushPermissionKey),
      'denied',
    );
  });

  test('runs once', () async {
    final store = await seeded();
    await FirestoreFreshStartCleanup(store).run();
    await store.setString('u:uid-2:logged_meals_v1', '[]');

    expect(await FirestoreFreshStartCleanup(store).run(), isEmpty);
    expect(await store.getKeys(), contains('u:uid-2:logged_meals_v1'));
  });
}
