import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/entities/ai_chat_message.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/clear_ai_chat_history.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/get_ai_chat_history.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/send_ai_message.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/bloc/ai_assistant_bloc.dart';

/// Holds every reply until [reply] or [fail] is called, like a slow AI call.
class _SlowRepository implements AiAssistantRepository {
  final _history = <AiChatMessage>[];
  Completer<void>? _pending;

  void reply() => _pending?.complete();
  void fail() => _pending?.completeError(StateError('storage failed'));

  @override
  Stream<List<AiChatMessage>> get messagesStream => const Stream.empty();

  @override
  Future<void> initialize() async {}

  @override
  Future<List<AiChatMessage>> getHistory() async => List.of(_history);

  @override
  Future<AiChatMessage> sendMessage(String prompt) async {
    _pending = Completer<void>();
    await _pending!.future;
    final now = DateTime(2026, 12, 4, 10);
    _history.add(
      AiChatMessage(
        id: 'u1',
        sender: AiChatSender.user,
        text: prompt,
        timestamp: now,
      ),
    );
    final answer = AiChatMessage(
      id: 'a1',
      sender: AiChatSender.assistant,
      text: 'Here is an idea.',
      timestamp: now,
    );
    _history.add(answer);
    return answer;
  }

  @override
  Future<void> clearHistory() async => _history.clear();
}

AiAssistantBloc _bloc(_SlowRepository repository) => AiAssistantBloc(
  getHistory: GetAiChatHistory(repository),
  sendMessage: SendAiMessage(repository),
  clearHistory: ClearAiChatHistory(repository),
  minGap: Duration.zero,
);

void main() {
  // Owner report, 2026-12-04: the user's message appeared only together with
  // the reply. It must show as soon as it is sent.
  test('the sent message shows at once, before the reply arrives', () async {
    final repository = _SlowRepository();
    final bloc = _bloc(repository);
    addTearDown(bloc.close);

    bloc.add(const AiMessageSubmitted('Suggest a dinner'));
    await pumpEventQueue();

    expect(bloc.state.isSending, isTrue);
    expect(bloc.state.messages, hasLength(1));
    expect(bloc.state.messages.single.sender, AiChatSender.user);
    expect(bloc.state.messages.single.text, 'Suggest a dinner');

    repository.reply();
    await pumpEventQueue();

    expect(bloc.state.isSending, isFalse);
    expect(bloc.state.messages.map((m) => m.sender), [
      AiChatSender.user,
      AiChatSender.assistant,
    ]);
  });

  test('a failed send keeps the message and reports the error', () async {
    final repository = _SlowRepository();
    final bloc = _bloc(repository);
    addTearDown(bloc.close);

    bloc.add(const AiMessageSubmitted('Suggest a dinner'));
    await pumpEventQueue();
    repository.fail();
    await pumpEventQueue();

    expect(bloc.state.isSending, isFalse);
    expect(bloc.state.errorMessage, isNotNull);
    expect(bloc.state.messages.single.text, 'Suggest a dinner');
  });
}
