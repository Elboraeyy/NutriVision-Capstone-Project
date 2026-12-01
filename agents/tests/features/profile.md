# Profile & Settings Test Plan

## Scope

Presentation alignment of `ProfileScreen` (route `profile`) with Figma frame
`206:6091` "Profile & Settings" (see
`docs/figma/profile/profile-settings/design-notes.md`). Routes, blocs,
domain, data and dependencies are unchanged. The sign-out dialog (#33) and
the three settings screens (#30–#32) are untouched.

Changes:

- `profile_widgets.dart`: `ProfileHeader` (left-aligned "NutriVision",
  "Profile & settings.", "Your nutrition, your way.", curved backdrop behind
  the card), `ProfileSummaryCard` (surface green, avatar with a dark ring,
  name 26, "Your NutriVision profile"), `AccountSettingsSection` and its rows
  (surface green card, 40 soft green icon circles, title 14 bold, subtitle
  12, chevrons, border-green dividers; sign out in `errorRed`). The rows
  announce title and subtitle as one button label. `ProfileFloatingNavBar`
  is unchanged (the sub-screens use it).
- `profile_screen.dart` rewritten (thin).

Decisions (2026-11-29):

- Row subtitles use the Figma copy instead of the earlier computed summaries
  (goal · kcal, reminder counts, AI on/off); the card subtitle is "Your
  NutriVision profile" instead of the email. The sub-screens show the live
  values.
- Sign out uses `AppColors.errorRed` (#C64F45), not the Figma #C0392B (open
  question in the notes); the state is also shown by the icon and label.
- The signed-out listener now reacts only to a change to `signedOut`, so an
  unrelated rebuild while signed out cannot navigate again.
- The card stays floating over the header (established pattern); the
  settings list scrolls beneath it.

## Verification Cases

1. Header, card (name, subtitle), "Account settings", the three rows (title,
   subtitle, button semantics) and the sign out row.
2. Sign out uses the error colour and an icon.
3. Without a name the card says "Guest".
4. Each settings row opens its route.
5. Sign out opens the confirmation; Cancel keeps the session.
6. Confirming signs out, shows "You have been logged out." and opens Sign in.
7. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3 with a
   long name.

## Executable Proof

- [`test/features/profile_screen_test.dart`](../../../test/features/profile_screen_test.dart)
  covers cases 1–7.
- [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  covers the Profile suite navigation.
- Visual comparison: local renders in
  `build/visual_review/profile/profile-settings/after/`.
