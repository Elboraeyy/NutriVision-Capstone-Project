import 'ai_generated_recipe.dart';

enum AiChatSender { user, assistant }

/// Where an assistant reply came from.
enum AiReplySource {
  /// The AI service (Gemini).
  ai,

  /// The built-in rule-based assistant, used when the AI service is off,
  /// unavailable, or could not be used.
  local,
}

/// Single message in an AI Nutrition Assistant conversation.
class AiChatMessage {
  const AiChatMessage({
    required this.id,
    required this.sender,
    required this.text,
    required this.timestamp,
    this.suggestedRecipeIds = const [],
    this.source = AiReplySource.local,
    this.generatedRecipes = const [],
  });

  final String id;
  final AiChatSender sender;
  final String text;
  final DateTime timestamp;

  /// Catalog recipes the reply recommends, in the order it names them.
  final List<String> suggestedRecipeIds;

  /// Where an assistant reply came from (user messages keep the default).
  final AiReplySource source;

  /// Recipes the AI wrote itself for this reply (never from the catalog).
  final List<AiGeneratedRecipe> generatedRecipes;

  /// The first recommended recipe, if any.
  String? get suggestedRecipeId =>
      suggestedRecipeIds.isEmpty ? null : suggestedRecipeIds.first;

  bool get fromAi =>
      sender == AiChatSender.assistant && source == AiReplySource.ai;

  Map<String, dynamic> toJson() => {
    'id': id,
    'sender': sender.name,
    'text': text,
    'timestamp': timestamp.toIso8601String(),
    'suggestedRecipeIds': suggestedRecipeIds,
    'source': source.name,
    'generatedRecipes': [for (final r in generatedRecipes) r.toJson()],
  };

  factory AiChatMessage.fromJson(Map<String, dynamic> json) {
    final senderName = json['sender'] as String? ?? 'assistant';
    final ids = json['suggestedRecipeIds'];
    final legacy = json['suggestedRecipeId'];
    return AiChatMessage(
      id: json['id'] as String? ?? '',
      sender: senderName == 'user' ? AiChatSender.user : AiChatSender.assistant,
      text: json['text'] as String? ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      suggestedRecipeIds: ids is List
          ? [
              for (final id in ids)
                if (id is String && id.isNotEmpty) id,
            ]
          : [if (legacy is String && legacy.isNotEmpty) legacy],
      // Messages saved before the source was recorded are treated as local.
      source: json['source'] == 'ai' ? AiReplySource.ai : AiReplySource.local,
      generatedRecipes: json['generatedRecipes'] is List
          ? [
              for (final item in json['generatedRecipes'] as List)
                ?AiGeneratedRecipe.tryParse(item),
            ]
          : const [],
    );
  }
}
