import '../repositories/profile_repository.dart';

class ClearUserData {
  const ClearUserData(this._repository);
  final ProfileRepository _repository;

  Future<void> call() => _repository.clearAllUserLogs();
}
