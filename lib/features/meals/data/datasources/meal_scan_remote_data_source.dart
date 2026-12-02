import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/meal_scan_exception.dart';

/// Asks the AI service to recognize the meal in a photo, through the
/// protected proxy (the model key never reaches the app).
abstract interface class MealScanRemoteDataSource {
  /// The proxy's `scan` object. Throws [MealScanException].
  Future<Map<String, dynamic>> scan({
    required String mimeType,
    required String base64Data,
  });
}

/// [MealScanRemoteDataSource] backed by the Supabase Edge Function `ai-chat`
/// in `scan` mode. The user's Firebase ID token goes in `x-firebase-token`.
/// Nothing is stored by the app or the function.
class SupabaseMealScanRemoteDataSource implements MealScanRemoteDataSource {
  SupabaseMealScanRemoteDataSource(
    this._functions,
    this._idToken, {
    this.timeout = const Duration(seconds: 35),
  });

  static const functionName = 'ai-chat';

  final FunctionsClient _functions;
  final Future<String?> Function() _idToken;

  /// Longest wait for the photo analysis.
  final Duration timeout;

  @override
  Future<Map<String, dynamic>> scan({
    required String mimeType,
    required String base64Data,
  }) async {
    final token = await _idToken();
    if (token == null || token.isEmpty) {
      throw const MealScanException(MealScanFailure.unavailable);
    }
    final Object? data;
    try {
      final response = await _functions
          .invoke(
            functionName,
            body: {
              'mode': 'scan',
              'image': {'mimeType': mimeType, 'data': base64Data},
            },
            headers: {'x-firebase-token': token},
          )
          .timeout(timeout);
      data = response.data;
    } on TimeoutException {
      throw const MealScanException(MealScanFailure.unavailable);
    } on FunctionException catch (error) {
      final details = error.details;
      final code = details is Map ? details['error'] : null;
      throw MealScanException(switch (error.status) {
        // The AI answered but named no food it could measure: ask for
        // another photo rather than reporting the service as down.
        422 when code == 'no_items' => MealScanFailure.unreadable,
        422 => MealScanFailure.notFood,
        429 => MealScanFailure.quota,
        400 || 413 => MealScanFailure.unreadable,
        _ => MealScanFailure.unavailable,
      });
    } on Object {
      throw const MealScanException(MealScanFailure.unavailable);
    }
    if (data is Map && data['scan'] is Map) {
      return Map<String, dynamic>.from(data['scan'] as Map);
    }
    throw const MealScanException(MealScanFailure.unavailable);
  }
}
