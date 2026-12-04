# Firebase Authentication Test Plan

## Scope

Firebase Authentication (email/password, Google, sign-out, session
persistence, reset email) with the user profile in Firestore `users/{uid}`.
The recipe catalog stays in Supabase and is unchanged.

- Domain: `AuthRepository` with `signInWithGoogle({termsAccepted})`,
  `acceptTerms()`, `declineTerms()`, `sendPasswordResetEmail()`;
  `AuthSignInResult` (`isNewUser`, `requiresTermsAcceptance`);
  `AuthException` (`AuthErrorCode`); use cases `SignInWithGoogle`,
  `SendPasswordResetEmail`, `AcceptTerms`, `DeclineTerms`.
- Data: `FirebaseAuthRemoteDataSource` (`google_sign_in` 7 on Android/iOS,
  Firebase popup on web), `UserProfileRemoteDataSource` (Firestore),
  `UserProfileSync` (background, queued, persisted, retrying profile writes),
  `UserProfileDocument` (write-once/fill-missing payload),
  `FirebaseAuthErrorMapper`, `FirebaseAuthRepository`.
  `InMemoryAuthRepository` is memory-only (tests; nothing about accounts is
  stored on the device).
- Presentation: `AuthSessionBloc` (`termsRequired`, `TermsAccepted`,
  `TermsDeclined`, `isNewUser`, outside sign-out); terms dialog for new
  Google users from Sign In; Sign Up's checkbox covers Google there;
  email-only reset dialog; `AuthNavigation`.
- Onboarding routing: Splash asks `OnboardingBloc`
  (`OnboardingStatusRequested`) whether the signed-in account finished
  onboarding: finished → Home; otherwise (interrupted, new device) →
  onboarding. `InMemoryOnboardingRepository.initialize()` waits for an
  in-flight reload.
- Cleanup: `LegacyAccountDataCleanup` (run once from `main.dart`).
- Platform: iOS deployment target 15.0; iOS URL scheme; `firestore.rules`.

Owner decisions (2026-11-30): Firebase replaces local accounts; start fresh
(no migration of local users or their data); terms required before any
registration; reset by email link; email verification later.

## Verification Cases

1. Session restore scopes data by UID; signed-out devices restore to guest.
2. Sign-up keeps the name, emits one session change, and writes `users/{uid}`
   with `termsAcceptedAt`.
3. Wrong credentials show "Incorrect email or password."
4. Sign-in never waits for Firestore; a failed write is kept on the device
   and written after a restart; queues for different accounts are separate.
5. Existing `fullName`, `photoUrl`, `createdAt`, `termsAcceptedAt`, and
   `preferences` are never overwritten; missing values are filled in.
6. The payload uses only the fields allowed by `firestore.rules` (the test
   compares the rules' allowlist with `UserProfileDocument.allowedFields`).
7. Google: returning users sign in directly; new users accept the terms
   (Sign Up checkbox, or the dialog on Sign In) before registration; declining
   or closing the app during the dialog removes the new account; cancelling
   the picker is not an error; account conflicts show a clear message.
8. Password reset gives the same message for registered and unknown emails;
   invalid format and network errors are reported.
9. Splash: finished onboarding → Home; unfinished → onboarding; new device →
   onboarding.
10. Legacy cleanup removes only old account keys and email-scoped data, once;
    Firebase/guest data and other keys stay.
11. Names: Sign Up rejects names over `AuthLimits.maxNameLength` (100) with
    "Name must be 100 characters or fewer." and shows it under the field
    without cutting the input; Google names over 100 are shortened only in
    the Firestore value (`UserProfileDocument.fitFullName`), between
    characters, and the app keeps the full name.
12. `firestore.rules`: `termsAcceptedAt` must equal `request.time` when first
    written (create or update) and never changes afterwards.
13. Profile sync errors: permanent Firestore codes (`permission-denied`,
    `invalid-argument`, `failed-precondition`, `not-found`, ...) stop at once
    and keep the change queued for the next sign-in or app start; temporary
    ones (`unavailable`, `deadline-exceeded`, timeouts, ...) are retried with
    backoff.

14. Session protection (H1): a restored session is checked with the server
    in the background (`revalidateSession`, at most once per 5 minutes, and
    again when the app resumes). `user-disabled`, `user-not-found`,
    `user-token-expired`, and `invalid-user-token` sign the device out; the
    account is never deleted. Network and unknown errors keep the session.
    A session ending outside the app (from any status that holds a user)
    emits `signedOut` with `AuthSignOutReason.sessionEnded`;
    `AuthSessionGuard` leaves any non-public route for Sign In with one
    warning toast. The app's own sign-out is `userRequested` and is handled
    by Profile only.
15. Double submit (H2): Sign In and Create account are disabled while a
    request runs, and the bloc ignores auth requests while `loading`; a
    double tap creates one account and never ends in `failure`.
16. Terms for returning Google accounts (M1): a returning account without
    `termsAcceptedAt` (or when it cannot be checked) is asked; an acceptance
    queued on the device or the Sign Up checkbox counts without a read.
    Accepting keeps `isNewUser` false (no onboarding reset). Declining, or
    closing the app during the dialog, only signs a returning account out;
    only a brand-new account is removed (`auth.pending_terms_new`).
17. Offline profile sync (M2): reads use
    `ServerTimestampBehavior.estimate`, so pending `createdAt` /
    `termsAcceptedAt` are not sent again; a write whose temporary retries
    ran out is retried on revalidation; a permanent failure is not.
18. Splash (M4): the failsafe waits `displayDuration` + 12 s (covers the
    10 s restore timeout); a slow restore still opens Home; an unresolved
    onboarding check uses the profile already loaded.
19. Sign-out failure (L2): the user stays signed in and Profile shows an
    error toast.
20. Error mappings (L6): `user-token-expired`, `invalid-user-token`
    (session expired), `internal-error`, `web-network-request-failed`
    (network), `quota-exceeded` (too many requests), `invalid-api-key`,
    `app-not-authorized` (unavailable), `user-mismatch` (invalid
    credentials).

Executable tests: `test/features/firebase_auth_test.dart`,
`test/features/auth_session_cubit_test.dart`,
`test/features/auth_screens_test.dart`.

## Not testable here (needs the Firebase project or a device)

- Firestore rules against the emulator or production.
- Google Sign-In on Android (needs SHA fingerprints), iOS (needs macOS), and
  web (authorized domain, popup).
- Real `users/{uid}` documents and reset emails.
- Disabling or deleting an account in the Firebase Console and returning to
  the app (owner-run manual check; the app never changes Console settings).
- Offline Firestore writes on a real device (airplane mode).
