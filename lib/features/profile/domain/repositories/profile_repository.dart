import '../entities/profile_settings.dart';

/// Repository contract for managing user profile settings, data export, and cleanup.
abstract class ProfileRepository {
  Stream<ProfileSettings> get changes;
  Future<void> initialize();
  Future<ProfileSettings> getSettings();
  Future<void> saveSettings(ProfileSettings settings);
  Future<Map<String, dynamic>> exportUserData();
  Future<void> clearAllUserLogs();

  // --- Account deletion (docs/user-data-architecture.md, section 9) -------

  /// Deletes all of the signed-in account's data: its cloud data (every
  /// document under `users/{uid}`) and its data on this device (including
  /// the AI chat). Records the deletion as pending first, so an interrupted
  /// deletion can be finished later. Throws when the cloud data cannot be
  /// deleted (for example offline); safe to call again.
  Future<void> deleteAllUserData();

  /// The account whose deletion was started on this device and not
  /// finished, or null.
  Future<String?> pendingAccountDeletion();

  /// Forgets the pending deletion once the account itself is deleted.
  Future<void> clearPendingAccountDeletion();
}
