import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/repositories/profile_photo_repository.dart';

/// [ProfilePhotoPicker] backed by the device camera and photo library. The
/// photo is reduced to a small square-ish JPEG when picked.
class ImagePickerProfilePhotoPicker implements ProfilePhotoPicker {
  ImagePickerProfilePhotoPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// The longest side of the kept photo, in pixels.
  static const maxSide = 512.0;
  static const quality = 82;

  @override
  Future<Uint8List?> pick(ProfilePhotoSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source == ProfilePhotoSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: maxSide,
        maxHeight: maxSide,
        imageQuality: quality,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        throw const ProfilePhotoException(ProfilePhotoFailure.unreadable);
      }
      return bytes;
    } on ProfilePhotoException {
      rethrow;
    } on PlatformException catch (error) {
      final denied =
          error.code.contains('access_denied') ||
          error.code.contains('access_restricted');
      throw ProfilePhotoException(
        denied
            ? ProfilePhotoFailure.permissionDenied
            : ProfilePhotoFailure.unreadable,
      );
    } on Object {
      throw const ProfilePhotoException(ProfilePhotoFailure.unreadable);
    }
  }
}

/// No camera or library (widget tests, unsupported platforms).
class NoProfilePhotoPicker implements ProfilePhotoPicker {
  const NoProfilePhotoPicker();

  @override
  Future<Uint8List?> pick(ProfilePhotoSource source) async =>
      throw const ProfilePhotoException(ProfilePhotoFailure.unavailable);
}
