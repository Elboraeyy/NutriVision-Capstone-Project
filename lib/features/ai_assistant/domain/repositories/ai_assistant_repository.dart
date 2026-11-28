import '../entities/ai_chat_message.dart';

/// Backend-agnostic contract for context-aware NutriVision AI assistant chat.
abstract class AiAssistantRepository {
  Stream<List<AiChatMessage>> get messagesStream;
  Future<void> initialize();
  Future<List<AiChatMessage>> getHistory();
  Future<AiChatMessage> sendMessage(String prompt);
  Future<void> clearHistory();
}
