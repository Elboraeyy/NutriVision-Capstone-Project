import '../entities/ai_chat_message.dart';
import '../repositories/ai_assistant_repository.dart';

class GetAiChatHistory {
  const GetAiChatHistory(this._repository);
  final AiAssistantRepository _repository;

  Future<List<AiChatMessage>> call() => _repository.getHistory();
}
