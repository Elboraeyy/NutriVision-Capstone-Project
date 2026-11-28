import '../entities/auth_user.dart';

abstract interface class AuthRepository {
  AuthUser? get currentUser;

  /// Stable scope identifier used to isolate persisted user data.
  String get currentScopeId;

  bool get hasSeenWelcome;

  /// Broadcasts session transitions (sign in, sign up, sign out, restore).
  Stream<AuthUser?> get userChanges;

  Future<void> initialize();

  Future<void> markWelcomeSeen();

  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<AuthUser> signIn({required String email, required String password});

  Future<void> resetPassword({
    required String email,
    required String newPassword,
  });

  Future<void> signOut();
}
