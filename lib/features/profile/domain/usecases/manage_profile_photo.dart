import 'dart:typed_data';

import '../repositories/profile_photo_repository.dart';

class GetProfilePhoto {
  const GetProfilePhoto(this._repository);
  final ProfilePhotoRepository _repository;

  Future<Uint8List?> call() => _repository.getPhoto();
}

class ChooseProfilePhoto {
  const ChooseProfilePhoto(this._repository);
  final ProfilePhotoRepository _repository;

  /// The new photo, or null when the user cancelled.
  Future<Uint8List?> call(ProfilePhotoSource source) =>
      _repository.choosePhoto(source);
}

class RemoveProfilePhoto {
  const RemoveProfilePhoto(this._repository);
  final ProfilePhotoRepository _repository;

  Future<void> call() => _repository.removePhoto();
}
