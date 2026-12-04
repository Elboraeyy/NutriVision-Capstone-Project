import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/food_estimate_exception.dart';

/// Asks the AI service to check a typed food name, through the protected
/// proxy (the model key never reaches the app).
abstract interface class FoodEstimateRemoteDataSource {
  /// The proxy's `food` object, or null when the name is not a food.
  /// Throws [FoodEstimateException].
  Future<Map<String, dynamic>?> estimate(String name);
}

/// [FoodEstimateRemoteDataSource] backed by the Supabase Edge Function
/// `ai-chat` in `food` mode. Only the food name is sent, never the user's
/// allergies or other data. The user's Firebase ID token goes in
/// `x-firebase-token`. Nothing is stored by the app or the function.
class SupabaseFoodEstimateRemoteDataSource
    implements FoodEstimateRemoteDataSource {
  SupabaseFoodEstimateRemoteDataSource(
    this._functions,
    this._idToken, {
    this.timeout = const Duration(seconds: 15),
  });

  static const functionName = 'ai-chat';

  final FunctionsClient _functions;
  final Future<String?> Function() _idToken;

  /// Longest wait for the check.
  final Duration timeout;

  @override
  Future<Map<String, dynamic>?> estimate(String name) async {
    final token = await _idToken();
    if (token == null || token.isEmpty) {
      throw const FoodEstimateException(FoodEstimateFailure.unavailable);
    }
    final Object? data;
    try {
      final response = await _functions
          .invoke(
            functionName,
            body: {'mode': 'food', 'name': name},
            headers: {'x-firebase-token': token},
          )
          .timeout(timeout);
      data = response.data;
    } on TimeoutException {
      throw const FoodEstimateException(FoodEstimateFailure.unavailable);
    } on FunctionException catch (error) {
      final details = error.details;
      final code = details is Map ? details['error'] : null;
      if (error.status == 422 && code == 'not_food') return null;
      throw FoodEstimateException(
        error.status == 429
            ? FoodEstimateFailure.quota
            : FoodEstimateFailure.unavailable,
      );
    } on Object {
      throw const FoodEstimateException(FoodEstimateFailure.unavailable);
    }
    if (data is Map && data['food'] is Map) {
      return Map<String, dynamic>.from(data['food'] as Map);
    }
    throw const FoodEstimateException(FoodEstimateFailure.unavailable);
  }
}
