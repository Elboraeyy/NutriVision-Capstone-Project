import '../../domain/entities/profile_settings.dart';

/// The `settings` section of `users/{uid}/preferences/current`.
///
/// The same document holds the onboarding feature's `onboarding` section;
/// each feature writes only its own section (`mergeFields`). The
/// device-only `pushPermissionStatus` is never synced: it stays in local
/// storage under [pushPermissionKey]. Values are brought within the limits
/// of `firestore.rules` before writing.
abstract final class SettingsPreferencesSection {
  /// `users/{uid}/<collection>/<documentId>`; the same document as the
  /// onboarding section.
  static const collection = 'preferences';
  static const documentId = 'current';
  static const field = 'settings';
  static const schemaVersionField = 'schemaVersion';
  static const updatedAtField = 'updatedAt';
  static const schemaVersion = 1;

  /// Device-wide local key for the OS notification permission (D6).
  static const pushPermissionKey = 'device.push_permission_status';

  /// Every field of the section. `firestore.rules` allows exactly these.
  static const fields = {
    'mealReminders',
    'waterReminders',
    'weeklyInsights',
    'reminderHour',
    'reminderMinute',
    'shareAnonymousAnalytics',
    'allowAiContext',
    'mealScheduleLabel',
    'waterScheduleLabel',
    'reminderSound',
    'quietHoursLabel',
  };

  static const maxTextLength = 100;

  /// The synced fields of [settings] (without `pushPermissionStatus`).
  static Map<String, Object?> toFirestore(ProfileSettings settings) => {
    'mealReminders': settings.mealReminders,
    'waterReminders': settings.waterReminders,
    'weeklyInsights': settings.weeklyInsights,
    'reminderHour': settings.reminderHour.clamp(0, 23),
    'reminderMinute': settings.reminderMinute.clamp(0, 59),
    'shareAnonymousAnalytics': settings.shareAnonymousAnalytics,
    'allowAiContext': settings.allowAiContext,
    'mealScheduleLabel': _text(settings.mealScheduleLabel),
    'waterScheduleLabel': _text(settings.waterScheduleLabel),
    'reminderSound': _text(settings.reminderSound),
    'quietHoursLabel': _text(settings.quietHoursLabel),
  };

  /// The settings stored in a section read from Firestore (defaults when
  /// there is none), with this device's [pushPermissionStatus].
  static ProfileSettings fromFirestore(
    Object? section, {
    required String pushPermissionStatus,
  }) {
    // No settings yet (a new account): the defaults, AI context on (owner
    // decision, 2026-12-04). Stored settings without it keep it off.
    if (section is! Map) {
      return ProfileSettings(pushPermissionStatus: pushPermissionStatus);
    }
    final map = {for (final e in section.entries) e.key.toString(): e.value};
    return ProfileSettings.fromJson({
      ...map,
      'pushPermissionStatus': pushPermissionStatus,
    });
  }

  static String? _text(String? value) {
    if (value == null) return null;
    return value.length <= maxTextLength
        ? value
        : value.substring(0, maxTextLength);
  }
}
