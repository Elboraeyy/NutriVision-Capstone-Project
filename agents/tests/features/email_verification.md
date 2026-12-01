# Email Verification Test Plan

## Scope

Soft email verification for email/password accounts (owner decision,
2026-12-01): the app stays usable and sign-up still opens onboarding.
Google accounts are verified by Google and are not affected. No Firebase
configuration or `firestore.rules` change; Firebase's default verification
email template is used.

- Data: `FirebaseAuthRemoteDataSource` gains `isCurrentEmailVerified`,
  `sendEmailVerification()`, and `reloadEmailVerified()`.
- Domain: `AuthRepository.emailNeedsVerification`,
  `sendEmailVerification()`, and `refreshEmailVerification()`; use cases
  `SendEmailVerification` and `CheckEmailVerification`.
- `FirebaseAuthRepository.signUp` sends the link in the background; a failure
  never fails sign-up. `InMemoryAuthRepository` has nothing to verify.
- Presentation: `EmailVerificationBloc` (auth), registered in
  `lib/app/app.dart`. Privacy & data management shows "Verify your email"
  (`EmailVerificationCard`) below "View your data" only while the email is
  not verified, with "Resend email" and "I've verified". Results are shown
  with `AppToast`: sent (success), send failed (error, user-safe message),
  verified (success), not verified yet (info). Opening the screen checks the
  status quietly, without a toast.

## Verification Cases

1. Signing up with email sends one verification email; the account then
   needs verification.
2. A failed verification email (for example offline) never fails sign-up.
3. Google accounts and signed-out users have nothing to verify; resend sends
   nothing for them.
4. Checking reads the server: after the link is opened the account no longer
   needs verification; offline the last known status is kept.
5. Resending sends again; `too-many-requests` reaches the user as an error.
6. The bloc reports sent / send failed / verified / not verified yet once
   per action, and signing out clears the status.
7. The card appears only for an unverified account, disappears after a
   successful check, and resend shows a confirmation.

Executable tests: `test/features/firebase_auth_test.dart` ("email
verification (soft)", cases 1–5; against the repository without
verification, cases 1, 4, and 5 fail, and 2–3 guard against regressions) and
`test/features/email_verification_test.dart` (bloc and Privacy & data
management, cases 6–7).

## Manual check (real Firebase project)

1. Sign up with a new email: onboarding opens as before, and the inbox
   receives Firebase's verification email (check spam).
2. Profile → Privacy & data management shows "Verify your email" with the
   address. "Resend email" shows "Verification email sent to …" and a second
   email arrives.
3. Open the link, return to the app, tap "I've verified": "Your email is
   verified." and the card disappears; it stays hidden after a restart.
4. Tap "I've verified" before opening the link: "Not verified yet…".
5. A Google account never shows the card.

Result: all five checks passed on real devices, as reported by the owner on
2026-12-01.
