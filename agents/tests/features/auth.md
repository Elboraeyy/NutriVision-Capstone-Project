# Auth Feature Test Plan

## Acceptance matrix

- [ ] Valid sign in creates the expected session state.
- [ ] Invalid credentials produce a controlled failure and visible feedback.
- [ ] Sign up validates required fields and terms selection.
- [ ] Successful sign up preserves the current transition into onboarding.
- [ ] Sign out clears the shared session source of truth.
- [ ] Password visibility remains local UI state.
- [ ] Loading prevents duplicate submissions.

## Required executable coverage

- [x] Existing session state test: `test/features/auth_session_cubit_test.dart`.
- [ ] Sign-in Bloc/session event tests for success and failure.
- [ ] Sign-up validation and terms tests.
- [ ] Widget tests for sign-in/sign-up validation and navigation.
- [ ] Integration test for sign-up → onboarding.

## Figma alignment: Sign In & Sign Up (2026-11-29)

Scope: presentation of `SignInScreen` (Figma `206:5590`) and `SignUpScreen`
(Figma `206:5632`); see `docs/figma/auth/sign-in/design-notes.md` and
`docs/figma/auth/sign-up/design-notes.md`. Session Bloc, cubits, validation,
routes and the sign-up → onboarding transition are unchanged.

Changes:

- `AuthHeader` (new, on `AppGreenHeader`): 192 + status bar, left-aligned
  eyebrow/title/subtitle below the back row; text scale capped at 1.15 and
  scaled down if the block cannot fit the fixed header.
- `AppTextField` (only used here): 12 bold label, 50 high `surfaceGreen`
  field, 14.5 text.
- `AuthLinkText` / `AuthFooterLink` replace `AuthUnderlinedText` (red,
  underlined, non-theme 'serif' font). Footers are single 44 pt buttons.
- Sign Up: static password rule, `PasswordMatchHint`, `TermsAgreement`
  (rounded box, bold document names, checkbox semantics), email check icon
  when valid, left-aligned "Personal details…" note.

Verification cases:

1. Sign In shows the Figma texts; links use the theme font, dark green, no
   underline.
2. Sign In footer is ≥ 44 pt and opens Sign Up; Sign Up footer opens Sign In.
3. "Forgot password?" still opens the reset dialog.
4. Sign Up shows the Figma texts and the static password rule.
5. Confirm password shows "Passwords must match." / "Passwords match. You’re
   ready to go.".
6. A valid email swaps the mail icon for a check.
7. The terms row toggles and reports its checked state.
8. At text scale 1.3 the eyebrow stays below the back action.
9. No overflow on both screens at 320×568, 390×844, 430×932 and text scale
   1.0 / 1.3.

Executable proof:

- [`test/features/auth_screens_test.dart`](../../../test/features/auth_screens_test.dart)
  covers cases 1, 2 and 4–9.
- [`test/features/full_figma_flow_test.dart`](../../../test/features/full_figma_flow_test.dart)
  covers case 3.
- Visual comparison: `build/visual_review/auth/sign-in/after/` and
  `build/visual_review/auth/sign-up/after/` (before: `…/before/`).

## Back after sign-up (owner report, 2026-12-03)

Going back from onboarding reopened the filled Sign Up form, and Create
account then failed with "An account already exists for this email", because
onboarding was pushed over Sign Up while the account already existed.

- A new account (email or Google) now replaces the auth screens with the
  first onboarding step (`AuthNavigation.afterSignIn` uses `goNamed`).
- On the first step of a signed-in setup, Back (header or system gesture)
  asks with the shared sign-out confirmation: Cancel stays; Sign out ends the
  session and opens Welcome. Later steps still go back one step.

Executable tests (`test/features/firebase_auth_test.dart`, Auth screens and
routing): back never reopens Sign Up (failed first: Sign Up was found),
cancelling keeps the user signed in on Goal, confirming signs out to Welcome,
and a returning user resuming onboarding is asked too (failed first: no
dialog).
