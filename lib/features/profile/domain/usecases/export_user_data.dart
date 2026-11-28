import '../repositories/profile_repository.dart';

class ExportUserData {
  const ExportUserData(this._repository);
  final ProfileRepository _repository;

  Future<Map<String, dynamic>> call() => _repository.exportUserData();
}
