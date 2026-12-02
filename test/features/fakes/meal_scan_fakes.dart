import 'dart:async';
import 'dart:typed_data';

import 'package:nutrivision_capstone_project/features/meals/data/datasources/meal_scan_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_photo.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/entities/meal_scan_exception.dart';
import 'package:nutrivision_capstone_project/features/meals/domain/repositories/meal_scan_repository.dart';

/// A small stand-in photo.
final Uint8List fakePhotoBytes = Uint8List.fromList(List.filled(64, 7));

/// A camera and library that return [photo] (or cancel, or fail on demand).
class FakeMealPhotoPicker implements MealPhotoPicker {
  FakeMealPhotoPicker({MealPhoto? photo})
    : photo = photo ?? MealPhoto(bytes: fakePhotoBytes);

  MealPhoto? photo;
  MealScanException? error;
  final List<MealPhotoSource> sources = [];

  /// Cancelled by the user: nothing is picked.
  bool cancel = false;

  @override
  Future<MealPhoto?> pick(MealPhotoSource source) async {
    sources.add(source);
    final failure = error;
    if (failure != null) throw failure;
    return cancel ? null : photo;
  }
}

/// The AI service's `scan` JSON for a chicken and rice meal.
Map<String, dynamic> chickenBowlScan() => {
  'name': 'Chicken and rice bowl',
  'confidence': 'medium',
  'note': 'Portion sizes are guessed.',
  'items': [
    {
      'name': 'Grilled chicken',
      'grams': 120,
      'calories': 198,
      'protein': 37,
      'carbs': 0,
      'fat': 4,
    },
    {
      'name': 'White rice',
      'grams': 150,
      'calories': 195,
      'protein': 4,
      'carbs': 42,
      'fat': 0.5,
    },
    {
      'name': 'Mozzarella',
      'grams': 30,
      'calories': 85,
      'protein': 6,
      'carbs': 1,
      'fat': 6,
    },
  ],
};

/// The AI service for photo scans, answering with [reply] or failing.
class FakeMealScanRemote implements MealScanRemoteDataSource {
  FakeMealScanRemote({Map<String, dynamic>? reply})
    : reply = reply ?? chickenBowlScan();

  Map<String, dynamic> reply;
  MealScanException? error;
  Completer<void>? gate;
  final List<({String mimeType, String base64Data})> requests = [];

  @override
  Future<Map<String, dynamic>> scan({
    required String mimeType,
    required String base64Data,
  }) async {
    requests.add((mimeType: mimeType, base64Data: base64Data));
    final wait = gate;
    if (wait != null) await wait.future;
    final failure = error;
    if (failure != null) throw failure;
    return reply;
  }
}
