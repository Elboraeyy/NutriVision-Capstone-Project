import '../entities/profile_settings.dart';

/// Repository contract for managing user profile settings, data export, and cleanup.
abstract class ProfileRepository {
  Stream<ProfileSettings> get changes;
  Future<void> initialize();
  Future<ProfileSettings> getSettings();
  Future<void> saveSettings(ProfileSettings settings);
  Future<Map<String, dynamic>> exportUserData();
  Future<void> clearAllUserLogs();
}
