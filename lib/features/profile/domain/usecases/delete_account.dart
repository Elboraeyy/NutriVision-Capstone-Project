import '../../../auth/domain/entities/reauth_method.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../repositories/profile_repository.dart';

/// Deletes the signed-in account and all of its data, client-side
/// (docs/user-data-architecture.md, section 9).
///
/// Order:
/// 1. Confirm the user's identity again (account deletion needs a recent
///    sign-in), before anything is deleted.
/// 2. Stop this device's background writes for the account.
/// 3. Delete the account's data: cloud first, then this device (a pending
///    marker lets an interrupted deletion be finished later).
/// 4. Delete the Authentication account last, which ends the session.
/// 5. Forget the pending marker.
///
/// Every step can run again after a failure. Errors are rethrown:
/// `AuthException` (wrong password, cancelled Google choice,
/// `requiresRecentLogin`) or the data layer's error when the cloud data
/// could not be deleted (for example offline); the account is then kept.
class DeleteAccount {
  const DeleteAccount({
    required AuthRepository authRepository,
    required ProfileRepository profileRepository,
  }) : _auth = authRepository,
       _profile = profileRepository;

  final AuthRepository _auth;
  final ProfileRepository _profile;

  /// How the user confirms their identity first; null when signed out.
  ReauthMethod? get reauthMethod => _auth.reauthMethod;

  /// [password] is needed when the account signs in with a password.
  Future<void> call({String? password}) async {
    await _auth.reauthenticate(password: password);
    await _auth.prepareAccountDeletion();
    await _profile.deleteAllUserData();
    await _auth.deleteAccount();
    await _profile.clearPendingAccountDeletion();
  }
}
