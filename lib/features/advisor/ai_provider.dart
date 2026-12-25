import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

import '../couple/couple_hints_provider.dart';
import '../onboarding/mode_selection_state.dart';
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
          text: "Hello! I'm PreNest, your empathetic emotional companion and couple communication guide. I'm here to support you and your partner with reassurance, mutual care tips, and general healthcare insights. What's on your mind today?",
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

    // Immediately post user message and show loading indicator
    state = state.copyWith(
      messages: [...state.messages, userMessage],
      isLoading: true,
    );

    await _generateReply(trimmed, _contextualPrompt(trimmed), previousMessages);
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
      _contextualPrompt(failedMessage.retryPrompt!),
      priorMessages,
      retryErrorIndex: errorIndex,
    );
  }

  String _contextualPrompt(String prompt) {
    final stage = ref.read(stageProvider);
    final couple = ref.read(coupleProvider);
    final modeState = ref.read(modeSelectionProvider);
    final hintsState = ref.read(coupleHintsProvider);

    final activePartner = couple.activePartner;
    final otherPartner = couple.otherPartner;
    final activeMode = modeState.activeMode(stage);

    final activeHint = hintsState.activeSmartHint;
    final hintContext = (activeHint != null && activeHint.hintText.isNotEmpty)
        ? 'ActivePartnerHint=${activeHint.fromPartnerName}: "${activeHint.hintText}"'
        : 'ActivePartnerHint=None';

    final contextPrefix =
        '[Context: Partner=${activePartner.name}/${activePartner.role}, OtherPartner=${otherPartner.name}/${otherPartner.role}, Mode=${activeMode.title}, Stage=${stage.displayName}, $hintContext]';
    return '$contextPrefix $prompt';
  }

  Future<void> _generateReply(
    String userPrompt,
    String contextualPrompt,
    List<ChatMessage> previousMessages, {
    int? retryErrorIndex,
  }) async {
    final requestGeneration = ++_requestGeneration;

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
      _showError(error.message, userPrompt, retryErrorIndex: retryErrorIndex);
    } on Exception {
      if (requestGeneration != _requestGeneration) return;
      _showError(
        'Something went wrong while contacting Gemini. Please try again.',
        userPrompt,
        retryErrorIndex: retryErrorIndex,
      );
    }
  }

  void _showError(String message, String userPrompt, {int? retryErrorIndex}) {
    final updatedMessages = [...state.messages];
    final errorMessage = ChatMessage(
      text: message,
      isUser: false,
      timestamp: DateTime.now(),
      isError: true,
      retryPrompt: userPrompt,
    );
    if (retryErrorIndex == null) {
      updatedMessages.add(errorMessage);
    } else {
      updatedMessages[retryErrorIndex] = errorMessage;
    }
    state = state.copyWith(messages: updatedMessages, isLoading: false);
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
          text: "Hello! I'm PreNest, your empathetic companion. What's on your mind today?",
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
