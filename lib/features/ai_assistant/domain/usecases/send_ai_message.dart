import '../entities/ai_chat_message.dart';
import '../repositories/ai_assistant_repository.dart';

class SendAiMessage {
  const SendAiMessage(this._repository);
  final AiAssistantRepository _repository;

  Future<AiChatMessage> call(String prompt) => _repository.sendMessage(prompt);
}
