import '../entities/auth_sign_in_result.dart';
import '../entities/auth_user.dart';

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

  /// Checks with the server that the signed-in account still exists and is
  /// enabled. When it is not, the device is signed out (the account is
  /// never deleted) and [userChanges] emits null. Offline or other errors
  /// keep the session. Checks may be skipped when one ran recently.
  Future<void> revalidateSession();
}
