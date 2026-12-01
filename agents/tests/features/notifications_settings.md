# Notifications Settings Test Plan

## Scope

Presentation and feedback alignment of `NotificationsSettingsScreen` (route
`profile-notifications`) with Figma frame `206:5840` "Notifications
Settings" (see `docs/figma/profile/notifications-settings/design-notes.md`).
Routes, domain, data and dependencies are unchanged.

Changes:

- `notifications_settings_screen.dart` rewritten: shared `MealFlowHeader`
  ("← Profile & Settings", two-line "Notifications settings.", subtitle);
  cards scroll under the header; `ProfileFloatingNavBar` at the bottom (as on
  Goals / Privacy).
- `notifications_settings_widgets.dart` restyled: `DevicePermissionCard`
  (surface green), `ReminderScheduleCard` (soft green, plain icon),
  `SoundAndQuietHoursCard` (surface green), outline pills
  (`SettingsActionDropdown`, `SettingsPickerPill`) whose labels name their
  setting ("Meal reminders, Daily at 9:00 AM"). The old
  `NotificationsSettingsHeader` was removed (only used here).
- Saving now waits for `ProfileBloc`: success shows "Notification preferences
  saved." and returns; a failure or a 10 s timeout shows "Couldn’t save your
  preferences. Try again." and keeps the draft. Previously it confirmed and
  left before the save finished.
- `ProfileBloc` load/save errors are user-safe (no exception text); the
  Privacy screen shows the same messages.

Decisions (2026-11-29):

- Bottom navigation at the bottom (the Figma frame draws it under the header
  by mistake; open question).
- Meal and water reminders are on by default in `ProfileSettings` (9:00 AM,
  every 2 hours), so the screen shows those schedules until they are turned
  off; "No saved schedule" appears after "Turn off".
- The "Weekly insights summary" switch (not in Figma) stays in the sound
  card; it is an existing preference.
- Footer reads "Draft only · No changes yet" / "Draft only · Unsaved
  changes". Quiet hours keep the stored "10:00 PM - 7:00 AM" format so saved
  values still match.

## Verification Cases

1. Header, the four cards with the default schedules, every row and pill
   (pills are buttons named after their setting), note, Save, footer.
2. Choices update the draft: permission "Allowed", meal and water schedules,
   sound, quiet hours; the footer shows unsaved changes.
3. "Turn off" shows "No saved schedule" and "Choose".
4. Saving stores the draft, confirms and returns to Profile.
5. A failed save keeps the screen and draft, shows the error without
   exception text.
6. Back returns without saving.
7. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3.

## Executable Proof

- [`test/features/notifications_settings_screen_test.dart`](../../../test/features/notifications_settings_screen_test.dart)
  covers cases 1–7.
- [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  saves from this screen inside the Profile suite.
- Visual comparison: local renders in
  `build/visual_review/profile/notifications-settings/after/`.
