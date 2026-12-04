# Sign-out Confirmation Dialog Test Plan

## Scope

Presentation alignment of the sign-out confirmation
(`profile/presentation/widgets/sign_out_dialog.dart`) with Figma frame
`206:8432` "Conditional dialog · Sign out confirmation" (see
`docs/figma/profile/sign-out-confirmation/design-notes.md`). Routes, blocs,
domain, data and dependencies are unchanged. `ProfileScreen` keeps opening
the dialog through `showSignOutConfirmationDialog` and dispatching the
existing sign-out event when it resolves to `true`.

Changes:

- The dialog body is now a public `SignOutConfirmationDialog` widget;
  `showSignOutConfirmationDialog` keeps its signature (`Future<bool?>`).
- Figma layout: cream surface, radius 32, max width 320, "Sign out?" title
  (20, header semantics, names the route), close ✕ in a `surfaceGreen`
  circle with a 44×44 tap target and the "Close" tooltip, mutedGreen body
  copy, red "Sign out" pill and `surfaceGreen` "Cancel" pill (46 high).
- Body copy follows Figma: "You’ll be signed out of your NutriVision
  account. Your data and preferences will be saved."
- The content scrolls inside the dialog, so large text cannot overflow.

Decisions (2026-11-29):

- "Sign out" uses `AppColors.errorRed` (#C64F45), not the Figma #C0392B,
  matching the Profile decision; the action is also named by its label.
- The close button keeps a 44×44 tap target, which makes the header row a
  few pixels taller than in Figma.
- No toast in the dialog itself; the existing Profile listener shows
  "You have been logged out." after a confirmed sign-out.

## Verification Cases

1. Title, body copy, "Sign out" (error colour), "Cancel" and the close
   button are shown.
2. The title is a header that names the route for screen readers.
3. "Sign out" resolves `true` and closes the dialog.
4. "Cancel" resolves `false`.
5. The close button resolves `false`.
6. Tapping outside resolves `null` (no choice).
7. No overflow at 320×568, 390×844, 430×932 and text scale 1.0 / 1.3.
8. From Profile: Cancel keeps the session; confirming signs out, shows the
   logged-out toast and opens Sign in.

## Executable Proof

- [`test/features/sign_out_dialog_test.dart`](../../../test/features/sign_out_dialog_test.dart)
  covers cases 1–7.
- [`test/features/profile_screen_test.dart`](../../../test/features/profile_screen_test.dart)
  and [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  cover case 8.
- Visual comparison: local renders in
  `build/visual_review/profile/sign-out-confirmation/after/`.
