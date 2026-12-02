import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/entities/meal_photo.dart';
import '../../domain/entities/meal_scan_exception.dart';
import '../../domain/repositories/meal_scan_repository.dart';

/// [MealPhotoPicker] backed by the device camera and photo library. Photos
/// are reduced when they are picked and are never saved by the app.
class ImagePickerMealPhotoPicker implements MealPhotoPicker {
  ImagePickerMealPhotoPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// The longest side of the reduced photo, in pixels.
  static const maxSide = 1280.0;
  static const quality = 80;

  @override
  Future<MealPhoto?> pick(MealPhotoSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source == MealPhotoSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: maxSide,
        maxHeight: maxSide,
        imageQuality: quality,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        throw const MealScanException(MealScanFailure.unreadable);
      }
      return MealPhoto(bytes: bytes, mimeType: _mimeTypeOf(file));
    } on MealScanException {
      rethrow;
    } on PlatformException catch (error) {
      final denied =
          error.code.contains('access_denied') ||
          error.code.contains('access_restricted');
      throw MealScanException(
        denied ? MealScanFailure.permissionDenied : MealScanFailure.unreadable,
      );
    } on Object {
      throw const MealScanException(MealScanFailure.unreadable);
    }
  }

  static String _mimeTypeOf(XFile file) {
    final declared = file.mimeType;
    if (declared == 'image/png' || declared == 'image/webp') return declared!;
    final name = file.name.toLowerCase();
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}
