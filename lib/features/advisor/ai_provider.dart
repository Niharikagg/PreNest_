import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

import '../profile/profile_provider.dart';
import '../stage/stage_provider.dart';
import 'ai_service.dart';

@immutable
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final bool isError;
  final String? retryPrompt;

  const ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.isError = false,
    this.retryPrompt,
  });
}

@immutable
class ChatState {
  final List<ChatMessage> messages;
  final bool isLoading;

  const ChatState({required this.messages, this.isLoading = false});

  ChatState copyWith({List<ChatMessage>? messages, bool? isLoading}) {
    return ChatState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

final aiServiceProvider = Provider<AiService>((ref) {
  return AiService();
});

class ChatNotifier extends Notifier<ChatState> {
  static const int _maximumHistoryMessages = 12;

  late final AiService _aiService;
  int _requestGeneration = 0;

  @override
  ChatState build() {
    _aiService = ref.watch(aiServiceProvider);
    return ChatState(
      messages: [
        ChatMessage(
          text: "Hi, I'm PreNest. How can I help you today?",
          isUser: false,
          timestamp: DateTime.now(),
        ),
      ],
      isLoading: false,
    );
  }

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isLoading) return;

    final previousMessages = state.messages;
    final userMessage = ChatMessage(
      text: trimmed,
      isUser: true,
      timestamp: DateTime.now(),
    );
    state = state.copyWith(
      messages: [...state.messages, userMessage],
      isLoading: true,
    );
    await _generateReply(trimmed, previousMessages);
  }

  Future<void> retryLastFailedMessage() async {
    if (state.isLoading) return;

    final messages = state.messages;
    final errorIndex = messages.lastIndexWhere(
      (message) => message.isError && message.retryPrompt != null,
    );
    if (errorIndex < 1 || !messages[errorIndex - 1].isUser) return;

    final failedMessage = messages[errorIndex];
    final userMessage = messages[errorIndex - 1];
    if (userMessage.text != failedMessage.retryPrompt) return;

    final priorMessages = messages.take(errorIndex - 1).toList();
    state = state.copyWith(isLoading: true);
    await _generateReply(
      failedMessage.retryPrompt!,
      priorMessages,
      retryErrorIndex: errorIndex,
    );
  }

  Future<void> _generateReply(
    String prompt,
    List<ChatMessage> previousMessages, {
    int? retryErrorIndex,
  }) async {
    final requestGeneration = ++_requestGeneration;
    final stage = ref.read(stageProvider);
    final partnerRole = ref.read(coupleProvider).activePartner.role;
    final contextualPrompt =
        'Current journey stage: ${stage.displayName}.\n'
        'Partner profile role: $partnerRole.\nQuestion: $prompt';
    try {
      final reply = await _aiService.sendMessage(
        contextualPrompt,
        history: _toGeminiHistory(previousMessages),
      );
      if (requestGeneration != _requestGeneration) return;
      final updatedMessages = [...state.messages];
      final replyMessage = ChatMessage(
        text: reply,
        isUser: false,
        timestamp: DateTime.now(),
      );
      if (retryErrorIndex == null) {
        updatedMessages.add(replyMessage);
      } else {
        updatedMessages[retryErrorIndex] = replyMessage;
      }
      state = state.copyWith(messages: updatedMessages, isLoading: false);
    } on AiServiceException catch (error) {
      if (requestGeneration != _requestGeneration) return;
      final updatedMessages = [...state.messages];
      final errorMessage = ChatMessage(
        text: error.message,
        isUser: false,
        timestamp: DateTime.now(),
        isError: true,
        retryPrompt: prompt,
      );
      if (retryErrorIndex == null) {
        updatedMessages.add(errorMessage);
      } else {
        updatedMessages[retryErrorIndex] = errorMessage;
      }
      state = state.copyWith(messages: updatedMessages, isLoading: false);
    }
  }

  List<Content> _toGeminiHistory(List<ChatMessage> messages) {
    final failedUserIndices = <int>{
      for (final entry in messages.asMap().entries)
        if (entry.value.isError && entry.value.retryPrompt != null)
          entry.key - 1,
    };
    final conversation = <Content>[];
    for (final entry in messages.asMap().entries.skip(1)) {
      final message = entry.value;
      if (message.isError || failedUserIndices.contains(entry.key)) continue;
      conversation.add(
        message.isUser
            ? Content.text(message.text)
            : Content.model([TextPart(message.text)]),
      );
    }
    final historyStart = conversation.length > _maximumHistoryMessages
        ? conversation.length - _maximumHistoryMessages
        : 0;
    return conversation.skip(historyStart).toList(growable: false);
  }

  void clearChat() {
    _requestGeneration++;
    state = ChatState(
      messages: [
        ChatMessage(
          text: "Hi, I'm PreNest. How can I help you today?",
          isUser: false,
          timestamp: DateTime.now(),
        ),
      ],
      isLoading: false,
    );
  }
}

final chatProvider = NotifierProvider<ChatNotifier, ChatState>(() {
  return ChatNotifier();
});
