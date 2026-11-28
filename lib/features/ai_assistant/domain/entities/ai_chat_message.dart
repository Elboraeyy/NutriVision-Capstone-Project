enum AiChatSender { user, assistant }

/// Single message in an AI Nutrition Assistant conversation.
class AiChatMessage {
  const AiChatMessage({
    required this.id,
    required this.sender,
    required this.text,
    required this.timestamp,
    this.suggestedRecipeId,
  });

  final String id;
  final AiChatSender sender;
  final String text;
  final DateTime timestamp;
  final String? suggestedRecipeId;

  Map<String, dynamic> toJson() => {
    'id': id,
    'sender': sender.name,
    'text': text,
    'timestamp': timestamp.toIso8601String(),
    'suggestedRecipeId': suggestedRecipeId,
  };

  factory AiChatMessage.fromJson(Map<String, dynamic> json) {
    final senderName = json['sender'] as String? ?? 'assistant';
    return AiChatMessage(
      id: json['id'] as String? ?? '',
      sender: senderName == 'user' ? AiChatSender.user : AiChatSender.assistant,
      text: json['text'] as String? ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      suggestedRecipeId: json['suggestedRecipeId'] as String?,
    );
  }
}
