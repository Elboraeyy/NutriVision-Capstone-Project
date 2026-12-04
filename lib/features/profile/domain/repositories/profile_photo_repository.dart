import 'dart:typed_data';

/// Where a new profile photo comes from.
enum ProfilePhotoSource { camera, gallery }

/// Why a profile photo could not be set.
enum ProfilePhotoFailure { permissionDenied, unreadable, unavailable, storage }

class ProfilePhotoException implements Exception {
  const ProfilePhotoException(this.failure);

  final ProfilePhotoFailure failure;

  @override
  String toString() => 'ProfilePhotoException: ${failure.name}';
}

/// The device camera and photo library, for the profile photo.
abstract interface class ProfilePhotoPicker {
  /// A small JPEG of the chosen photo, or null when the user cancelled.
  /// Throws [ProfilePhotoException].
  Future<Uint8List?> pick(ProfilePhotoSource source);
}

/// The signed-in user's profile photo (owner request, 2026-12-04). It is
/// kept on this device only: it is not uploaded anywhere.
abstract class ProfilePhotoRepository {
  /// Fires when the photo or the signed-in account changes.
  Stream<void> get changes;

  /// The current photo, or null when there is none.
  Future<Uint8List?> getPhoto();

  /// Lets the user pick a photo from [source] and keeps it. Returns the new
  /// photo, or null when they cancelled. Throws [ProfilePhotoException].
  Future<Uint8List?> choosePhoto(ProfilePhotoSource source);

  Future<void> removePhoto();
}
