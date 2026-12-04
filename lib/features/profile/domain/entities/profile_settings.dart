/// Persistent user preferences for notifications, privacy, and personalization.
class ProfileSettings {
  const ProfileSettings({
    this.mealReminders = true,
    this.waterReminders = true,
    this.weeklyInsights = true,
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.shareAnonymousAnalytics = false,
    this.allowAiContext = true,
    this.pushPermissionStatus = 'notChecked',
    this.mealScheduleLabel,
    this.waterScheduleLabel,
    this.reminderSound,
    this.quietHoursLabel,
  });

  final bool mealReminders;
  final bool waterReminders;
  final bool weeklyInsights;
  final int reminderHour;
  final int reminderMinute;
  final bool shareAnonymousAnalytics;

  /// Whether the AI assistant may use the user's goals, daily totals, diet,
  /// and allergies (they are sent to the AI service). On for new accounts
  /// (owner decision, 2026-12-04); settings saved before without the field
  /// keep it off. The user can turn it off in Privacy & Data.
  final bool allowAiContext;
  final String pushPermissionStatus;
  final String? mealScheduleLabel;
  final String? waterScheduleLabel;
  final String? reminderSound;
  final String? quietHoursLabel;

  ProfileSettings copyWith({
    bool? mealReminders,
    bool? waterReminders,
    bool? weeklyInsights,
    int? reminderHour,
    int? reminderMinute,
    bool? shareAnonymousAnalytics,
    bool? allowAiContext,
    String? pushPermissionStatus,
    String? mealScheduleLabel,
    bool clearMealSchedule = false,
    String? waterScheduleLabel,
    bool clearWaterSchedule = false,
    String? reminderSound,
    bool clearReminderSound = false,
    String? quietHoursLabel,
    bool clearQuietHours = false,
  }) {
    return ProfileSettings(
      mealReminders: mealReminders ?? this.mealReminders,
      waterReminders: waterReminders ?? this.waterReminders,
      weeklyInsights: weeklyInsights ?? this.weeklyInsights,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      shareAnonymousAnalytics:
          shareAnonymousAnalytics ?? this.shareAnonymousAnalytics,
      allowAiContext: allowAiContext ?? this.allowAiContext,
      pushPermissionStatus: pushPermissionStatus ?? this.pushPermissionStatus,
      mealScheduleLabel: clearMealSchedule
          ? null
          : (mealScheduleLabel ?? this.mealScheduleLabel),
      waterScheduleLabel: clearWaterSchedule
          ? null
          : (waterScheduleLabel ?? this.waterScheduleLabel),
      reminderSound: clearReminderSound
          ? null
          : (reminderSound ?? this.reminderSound),
      quietHoursLabel: clearQuietHours
          ? null
          : (quietHoursLabel ?? this.quietHoursLabel),
    );
  }

  Map<String, dynamic> toJson() => {
    'mealReminders': mealReminders,
    'waterReminders': waterReminders,
    'weeklyInsights': weeklyInsights,
    'reminderHour': reminderHour,
    'reminderMinute': reminderMinute,
    'shareAnonymousAnalytics': shareAnonymousAnalytics,
    'allowAiContext': allowAiContext,
    'pushPermissionStatus': pushPermissionStatus,
    'mealScheduleLabel': mealScheduleLabel,
    'waterScheduleLabel': waterScheduleLabel,
    'reminderSound': reminderSound,
    'quietHoursLabel': quietHoursLabel,
  };

  factory ProfileSettings.fromJson(Map<String, dynamic> json) {
    return ProfileSettings(
      mealReminders: json['mealReminders'] as bool? ?? true,
      waterReminders: json['waterReminders'] as bool? ?? true,
      weeklyInsights: json['weeklyInsights'] as bool? ?? true,
      reminderHour: (json['reminderHour'] as num?)?.toInt() ?? 9,
      reminderMinute: (json['reminderMinute'] as num?)?.toInt() ?? 0,
      shareAnonymousAnalytics:
          json['shareAnonymousAnalytics'] as bool? ?? false,
      allowAiContext: json['allowAiContext'] as bool? ?? false,
      pushPermissionStatus:
          json['pushPermissionStatus'] as String? ?? 'notChecked',
      mealScheduleLabel: json['mealScheduleLabel'] as String?,
      waterScheduleLabel: json['waterScheduleLabel'] as String?,
      reminderSound: json['reminderSound'] as String?,
      quietHoursLabel: json['quietHoursLabel'] as String?,
    );
  }
}
