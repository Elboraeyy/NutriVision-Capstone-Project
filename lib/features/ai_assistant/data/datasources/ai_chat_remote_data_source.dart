import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/ai_generated_recipe.dart';
import '../models/ai_chat_request.dart';

/// The AI proxy could not answer (signed out, offline, timeout, quota, or a
/// bad answer). The assistant then uses its local reply.
class AiChatUnavailableException implements Exception {
  const AiChatUnavailableException(this.reason);

  /// A short code for logs and tests; never contains user text.
  final String reason;

  @override
  String toString() => 'AiChatUnavailableException: $reason';
}

/// Asks the AI model through the protected proxy. The model key never
/// reaches the app.
abstract interface class AiChatRemoteDataSource {
  /// Throws [AiChatUnavailableException] when no answer can be given.
  Future<AiRemoteReply> ask(AiChatRequest request);
}

/// [AiChatRemoteDataSource] backed by the Supabase Edge Function `ai-chat`.
///
/// The user's Firebase ID token goes in `x-firebase-token` so the function
/// can verify who is asking. Nothing is stored by the app or the function.
class SupabaseAiChatRemoteDataSource implements AiChatRemoteDataSource {
  SupabaseAiChatRemoteDataSource(
    this._functions,
    this._idToken, {
    this.timeout = const Duration(seconds: 22),
  });

  static const functionName = 'ai-chat';

  final FunctionsClient _functions;
  final Future<String?> Function() _idToken;

  /// Longest wait for an answer before the local reply is used.
  final Duration timeout;

  @override
  Future<AiRemoteReply> ask(AiChatRequest request) async {
    final token = await _idToken();
    if (token == null || token.isEmpty) {
      throw const AiChatUnavailableException('signed_out');
    }
    final Object? data;
    try {
      final response = await _functions
          .invoke(
            functionName,
            body: request.toJson(),
            headers: {'x-firebase-token': token},
          )
          .timeout(timeout);
      data = response.data;
    } on TimeoutException {
      throw const AiChatUnavailableException('timeout');
    } on FunctionException catch (error) {
      throw AiChatUnavailableException('status_${error.status}');
    } on Object {
      throw const AiChatUnavailableException('network');
    }
    if (data is! Map) throw const AiChatUnavailableException('bad_reply');
    final reply = data['reply'];
    if (reply is! String) throw const AiChatUnavailableException('bad_reply');
    final ids = data['recipeIds'];
    final legacy = data['recipeId'];
    final generated = data['generatedRecipes'];
    return AiRemoteReply(
      generatedRecipes: generated is List
          ? [
              for (final item in generated.take(2))
                ?AiGeneratedRecipe.tryParse(item),
            ]
          : const [],
      text: reply,
      recipeIds: ids is List
          ? [
              for (final id in ids)
                if (id is String && id.isNotEmpty) id,
            ]
          : [if (legacy is String && legacy.isNotEmpty) legacy],
    );
  }
}
