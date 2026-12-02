import 'dart:async';
import 'dart:convert';

import '../../../../core/storage/local_key_value_store.dart';
import '../../domain/entities/meal_photo.dart';
import '../../domain/entities/meal_scan_exception.dart';
import '../../domain/entities/scanned_meal.dart';
import '../../domain/repositories/meal_scan_repository.dart';
import '../datasources/meal_scan_remote_data_source.dart';
import '../models/scanned_meal_mapper.dart';

/// [MealScanRepository] that asks the AI service through [remote]. Without a
/// remote (tests, or no AI service) it cannot analyze and says so.
///
/// The consent to send photos is stored on this device only.
class AiMealScanRepository implements MealScanRepository {
  AiMealScanRepository({
    MealScanRemoteDataSource? remote,
    LocalKeyValueStore? store,
    this.timeout = const Duration(seconds: 40),
  }) : _remote = remote,
       _store = store;

  static const consentKey = 'device.ai_photo_consent_v1';

  /// Photos larger than this (after reduction) are refused.
  static const maxPhotoBytes = 2800000;

  final MealScanRemoteDataSource? _remote;
  final LocalKeyValueStore? _store;

  /// Longest wait overall; the proxy has its own shorter limit.
  final Duration timeout;

  bool? _memoryConsent;

  @override
  Future<bool?> photoConsent() async {
    final stored = await _store?.getString(consentKey);
    if (stored == 'granted') return true;
    if (stored == 'declined') return false;
    return _memoryConsent;
  }

  @override
  Future<void> setPhotoConsent(bool allowed) async {
    _memoryConsent = allowed;
    await _store?.setString(consentKey, allowed ? 'granted' : 'declined');
  }

  @override
  Future<ScannedMeal> analyze(MealPhoto photo) async {
    final remote = _remote;
    if (remote == null) {
      throw const MealScanException(MealScanFailure.unavailable);
    }
    if (photo.bytes.isEmpty || photo.bytes.length > maxPhotoBytes) {
      throw const MealScanException(MealScanFailure.unreadable);
    }
    final Map<String, dynamic> json;
    try {
      json = await remote
          .scan(mimeType: photo.mimeType, base64Data: base64Encode(photo.bytes))
          .timeout(timeout);
    } on MealScanException {
      rethrow;
    } on Object {
      throw const MealScanException(MealScanFailure.unavailable);
    }
    final meal = ScannedMealMapper.fromJson(json);
    if (meal == null) {
      throw const MealScanException(MealScanFailure.unavailable);
    }
    return meal;
  }
}
