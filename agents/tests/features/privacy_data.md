# Privacy & Data Management Test Plan

## Scope

Presentation alignment of `PrivacyDataScreen` (route `profile-privacy`) with
Figma frame `206:5750` "Privacy & Data Management" (see
`docs/figma/profile/privacy-data-management/design-notes.md`). Routes,
domain, data and dependencies are unchanged.

Changes:

- Header: the shared `AppFlowHeader` ("← Profile & Settings", two-line
  "Privacy & data management.", subtitle); the green band continues behind
  the first card. `PrivacyDataHeader` was removed.
- `privacy_data_widgets.dart` restyled (class names kept): `ViewYourDataCard`
  ("Open food diary" row), `PrivacyAndAiDataCard` (soft green; two switch
  rows that toggle when the row is tapped; "How photos are used"; "Review AI
  estimates"), `ManageAccountDataCard` ("Request data export" row with an
  exporting state; red "Clear food & water logs"; peach confirmation box
  with the acknowledgement checkbox, Cancel, and Delete enabled only after
  the box is ticked).
- `ProfileBloc` export/clear errors are user-safe ("Couldn’t prepare your
  export. Try again.", "Couldn’t clear your logs. Try again.").
- 2026-12-01: "Verify your email" (`EmailVerificationCard`) appears below
  "View your data" only while a password account's email is not verified;
  otherwise the screen is unchanged. See
  [`email_verification.md`](email_verification.md).

Decisions (2026-11-29):

- No fake features: the app has no account backend, so the destructive
  action stays "Clear food & water logs" (it clears local logs and keeps the
  account) instead of Figma's "Delete account & data". The confirmation copy
  says what is actually cleared.
- The switches stay the existing settings ("Use goals & intake in AI
  assistant", "Share anonymous usage diagnostics"). Figma's "Allow meal photo
  processing" would claim photos go to an AI service, which the local
  scanner does not do. Figma's "How photos are used" and "Review AI
  estimates" text is shown as guidance.
- The "Open food diary" subtitle uses the Figma copy instead of the earlier
  live counts.

## Verification Cases

1. Header, the three cards with every row, two switches, no confirmation
   box until requested.
2. "Open food diary" opens the diary.
3. The switches save the settings (tapping the row toggles).
4. "Request data export" opens the export dialog; Done closes it.
5. A failed export shows the error without exception text.
6. The confirmation keeps Delete disabled until the acknowledgement is
   ticked; Delete clears the logs once, closes the box and confirms.
7. Cancel closes the confirmation without clearing.
8. Back returns to Profile.
9. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3 with
   the confirmation open.

## Executable Proof

- [`test/features/privacy_data_screen_test.dart`](../../../test/features/privacy_data_screen_test.dart)
  covers cases 1–9.
- [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  covers the export dialog and the confirmation in the Profile suite.
- Visual comparison: local renders in
  `build/visual_review/profile/privacy-data-management/after/`.
