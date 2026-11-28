import '../entities/profile_settings.dart';
import '../repositories/profile_repository.dart';

class GetProfileSettings {
  const GetProfileSettings(this._repository);
  final ProfileRepository _repository;

  Future<ProfileSettings> call() => _repository.getSettings();
}
