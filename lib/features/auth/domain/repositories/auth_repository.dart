import '../entities/auth_sign_in_result.dart';
import '../entities/auth_user.dart';
import '../entities/reauth_method.dart';

/// Authentication contract. Implementations throw `AuthException` (from
/// `auth_exception.dart`) with a user-safe message when an action fails.
abstract interface class AuthRepository {
  AuthUser? get currentUser;

  /// Stable scope identifier used to isolate persisted user data.
  String get currentScopeId;

  bool get hasSeenWelcome;

  /// Broadcasts session transitions (sign in, sign up, sign out, restore).
  Stream<AuthUser?> get userChanges;

  Future<void> initialize();

  Future<void> markWelcomeSeen();

  /// Creates an account. The caller has already collected the user's
  /// acceptance of the terms (the Sign Up checkbox).
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<AuthUser> signIn({required String email, required String password});

  /// Signs in with Google, creating the account on first use.
  ///
  /// When a new account is created and [termsAccepted] is false, the result
  /// has `requiresTermsAcceptance` set: registration stays pending until
  /// [acceptTerms] or [declineTerms] is called.
  Future<AuthSignInResult> signInWithGoogle({bool termsAccepted = false});

  /// Completes a pending Google registration after the user accepts the
  /// terms.
  Future<AuthUser> acceptTerms();

  /// Cancels a pending Google registration: the new account is removed and
  /// the user is signed out.
  Future<void> declineTerms();

  /// Sends a password reset link to [email]. Succeeds whether or not the
  /// email has an account, so the response never reveals registration.
  Future<void> sendPasswordResetEmail({required String email});

  Future<void> signOut();

  /// Whether the last [signOut] happened while some of the account's changes
  /// had not reached the server yet (for example offline). They stay queued
  /// on this device and sync the next time this account signs in here while
  /// online.
  bool get lastSignOutLeftUnsyncedChanges;

  /// Checks with the server that the signed-in account still exists and is
  /// enabled. When it is not, the device is signed out (the account is
  /// never deleted) and [userChanges] emits null. Offline or other errors
  /// keep the session. Checks may be skipped when one ran recently.
  Future<void> revalidateSession();

  // --- Account deletion (docs/user-data-architecture.md, section 9) -------

  /// How the signed-in user confirms their identity again; null when
  /// signed out.
  ReauthMethod? get reauthMethod;

  /// Confirms the signed-in user's identity again, which account deletion
  /// requires shortly beforehand. [password] is needed for
  /// [ReauthMethod.password]. A wrong password throws `AuthException` with
  /// `invalidCredentials`.
  Future<void> reauthenticate({String? password});

  /// Stops this device's background writes for the signed-in account (queued
  /// profile writes), so nothing recreates its data while it is deleted.
  Future<void> prepareAccountDeletion();

  /// Deletes the signed-in account from Authentication and ends the session
  /// ([userChanges] emits null). Call after the account's data is deleted.
  /// Throws `AuthException` with `requiresRecentLogin` when the sign-in is
  /// too old; [reauthenticate] and call again.
  Future<void> deleteAccount();

  /// Whether the session most recently ended because [deleteAccount]
  /// deleted the account (false again after the next sign-in).
  bool get lastSessionEndWasAccountDeletion;

  // --- Email verification (soft: the app stays usable) ---------------------

  /// Whether the signed-in account signs in with a password and its email
  /// has not been verified yet. False when signed out and for Google
  /// accounts (Google verifies the email).
  bool get emailNeedsVerification;

  /// Sends a verification link to the signed-in account's email (again).
  /// Does nothing when [emailNeedsVerification] is false. Throws
  /// `AuthException` (for example `network` or `tooManyRequests`).
  Future<void> sendEmailVerification();

  /// Checks with the server whether the email was verified meanwhile and
  /// returns [emailNeedsVerification] afterwards. Offline or other errors
  /// keep the last known value.
  Future<bool> refreshEmailVerification();

  // --- Calling protected services --------------------------------------------

  /// A current Firebase ID token proving who the signed-in user is to a
  /// protected service (the AI proxy), or null when signed out or when it
  /// cannot be obtained (for example offline). Never log or store it.
  Future<String?> getIdToken();
}
