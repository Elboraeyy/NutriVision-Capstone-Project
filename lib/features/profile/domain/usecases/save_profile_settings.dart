import '../entities/profile_settings.dart';
import '../repositories/profile_repository.dart';

class SaveProfileSettings {
  const SaveProfileSettings(this._repository);
  final ProfileRepository _repository;

  Future<void> call(ProfileSettings settings) =>
      _repository.saveSettings(settings);
}
