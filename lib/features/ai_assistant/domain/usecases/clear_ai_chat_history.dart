import '../repositories/ai_assistant_repository.dart';

class ClearAiChatHistory {
  const ClearAiChatHistory(this._repository);
  final AiAssistantRepository _repository;

  Future<void> call() => _repository.clearHistory();
}
