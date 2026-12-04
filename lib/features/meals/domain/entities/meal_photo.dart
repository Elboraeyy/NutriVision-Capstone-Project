import 'dart:typed_data';

/// One meal photo, reduced for analysis. It is kept in memory only: the app
/// never saves it to the diary or to any server.
class MealPhoto {
  const MealPhoto({required this.bytes, this.mimeType = 'image/jpeg'});

  final Uint8List bytes;
  final String mimeType;
}

/// Where the user gets the meal photo from.
enum MealPhotoSource { camera, gallery }
