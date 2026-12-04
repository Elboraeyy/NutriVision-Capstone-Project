import '../entities/auth_exception.dart';
import '../entities/auth_limits.dart';
import '../entities/auth_user.dart';
import '../repositories/auth_repository.dart';

/// Changes the signed-in user's name, after checking it is not empty and
/// fits the stored length.
class UpdateDisplayName {
  const UpdateDisplayName(this._repository);

  final AuthRepository _repository;

  static const emptyMessage = 'Enter your name.';
  static const tooLongMessage =
      'Use at most ${AuthLimits.maxNameLength} characters.';

  Future<AuthUser> call(String name) {
    final trimmed = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) throw const AuthException(emptyMessage);
    if (trimmed.length > AuthLimits.maxNameLength) {
      throw const AuthException(tooLongMessage);
    }
    return _repository.updateName(trimmed);
  }
}
