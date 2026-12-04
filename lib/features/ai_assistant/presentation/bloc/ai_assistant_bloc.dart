import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/ai_chat_message.dart';
import '../../domain/repositories/ai_assistant_repository.dart';
import '../../domain/usecases/clear_ai_chat_history.dart';
import '../../domain/usecases/get_ai_chat_history.dart';
import '../../domain/usecases/send_ai_message.dart';

enum AiAssistantStatus { initial, loading, ready, failure }

sealed class AiAssistantEvent {
  const AiAssistantEvent();
}

final class AiAssistantStarted extends AiAssistantEvent {
  const AiAssistantStarted();
}

final class AiMessageSubmitted extends AiAssistantEvent {
  const AiMessageSubmitted(this.prompt);
  final String prompt;
}

final class AiHistoryCleared extends AiAssistantEvent {
  const AiHistoryCleared();
}

final class _AiMessagesSynced extends AiAssistantEvent {
  const _AiMessagesSynced(this.messages);
  final List<AiChatMessage> messages;
}

class AiAssistantState {
  const AiAssistantState({
    this.status = AiAssistantStatus.initial,
    this.messages = const [],
    this.isSending = false,
    this.errorMessage,
  });

  final AiAssistantStatus status;
  final List<AiChatMessage> messages;
  final bool isSending;
  final String? errorMessage;

  AiAssistantState copyWith({
    AiAssistantStatus? status,
    List<AiChatMessage>? messages,
    bool? isSending,
    String? errorMessage,
  }) {
    return AiAssistantState(
      status: status ?? this.status,
      messages: messages ?? this.messages,
      isSending: isSending ?? this.isSending,
      errorMessage: errorMessage,
    );
  }
}

class AiAssistantBloc extends Bloc<AiAssistantEvent, AiAssistantState> {
  AiAssistantBloc({
    required this.getHistory,
    required this.sendMessage,
    required this.clearHistory,
    AiAssistantRepository? repository,
    this.minGap = const Duration(seconds: 2),
    this.maxPerMinute = 10,
    DateTime Function()? clock,
  }) : _repository = repository,
       _clock = clock ?? DateTime.now,
       super(const AiAssistantState()) {
    on<AiAssistantStarted>(_onStarted);
    on<AiMessageSubmitted>(_onSubmitted);
    on<AiHistoryCleared>(_onCleared);
    on<_AiMessagesSynced>(_onSynced);

    _sub = _repository?.messagesStream.listen((msgs) {
      if (!isClosed) {
        add(_AiMessagesSynced(msgs));
      }
    });
  }

  final GetAiChatHistory getHistory;
  final SendAiMessage sendMessage;
  final ClearAiChatHistory clearHistory;
  final AiAssistantRepository? _repository;
  StreamSubscription<List<AiChatMessage>>? _sub;
  final DateTime Function() _clock;

  /// Shortest time between two messages, and the most messages in a minute.
  /// They keep a stuck button or a script from using up the free AI quota;
  /// nothing is stored.
  final Duration minGap;
  final int maxPerMinute;
  final List<DateTime> _sentAt = [];

  /// Shown when a message is sent too soon after the previous ones.
  static const tooFastMessage =
      'Please wait a moment before sending another message.';

  Future<void> _onStarted(
    AiAssistantStarted event,
    Emitter<AiAssistantState> emit,
  ) async {
    emit(state.copyWith(status: AiAssistantStatus.loading));
    try {
      await _repository?.initialize();
      final history = await getHistory();
      emit(state.copyWith(status: AiAssistantStatus.ready, messages: history));
    } catch (_) {
      emit(
        state.copyWith(
          status: AiAssistantStatus.failure,
          errorMessage: 'Couldn’t load your conversation. Try again.',
        ),
      );
    }
  }

  Future<void> _onSubmitted(
    AiMessageSubmitted event,
    Emitter<AiAssistantState> emit,
  ) async {
    if (event.prompt.trim().isEmpty || state.isSending) return;
    final now = _clock();
    _sentAt.removeWhere((t) => now.difference(t) >= const Duration(minutes: 1));
    if ((_sentAt.isNotEmpty && now.difference(_sentAt.last) < minGap) ||
        _sentAt.length >= maxPerMinute) {
      emit(state.copyWith(errorMessage: tooFastMessage));
      return;
    }
    _sentAt.add(now);
    // The user's message shows at once, before the reply (owner report,
    // 2026-12-04); the stored history replaces it when the reply arrives.
    final pending = AiChatMessage(
      id: 'pending-${now.microsecondsSinceEpoch}',
      sender: AiChatSender.user,
      text: event.prompt.trim(),
      timestamp: now,
    );
    emit(
      state.copyWith(isSending: true, messages: [...state.messages, pending]),
    );
    try {
      await sendMessage(event.prompt);
      final updated = await getHistory();
      emit(
        state.copyWith(
          status: AiAssistantStatus.ready,
          messages: updated,
          isSending: false,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          isSending: false,
          errorMessage: 'Couldn’t get a reply. Try again.',
        ),
      );
    }
  }

  Future<void> _onCleared(
    AiHistoryCleared event,
    Emitter<AiAssistantState> emit,
  ) async {
    await clearHistory();
    emit(state.copyWith(status: AiAssistantStatus.ready, messages: const []));
  }

  void _onSynced(_AiMessagesSynced event, Emitter<AiAssistantState> emit) {
    emit(
      state.copyWith(status: AiAssistantStatus.ready, messages: event.messages),
    );
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
