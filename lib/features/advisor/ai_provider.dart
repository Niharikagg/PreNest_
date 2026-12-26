import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

import '../couple/couple_hints_provider.dart';
import '../onboarding/mode_selection_state.dart';
import '../onboarding/onboarding_mcq_state.dart';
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

  late AiService _aiService;
  UserRole? _activeRole;
  int _requestGeneration = 0;
  final Map<UserRole, List<ChatMessage>> _messagesByRole = {};

  static List<ChatMessage> _welcomeMessages(UserRole role) => [
    ChatMessage(
      text: role.isMother
          ? "Hello! I'm PreNest, your private emotional companion and health guide. Your chats stay strictly private to Her profile. What's on your mind today?"
          : "Hello! I'm PreNest, your private partner support companion. Your chats stay strictly private to His profile. How can I support you today?",
      isUser: false,
      timestamp: DateTime.now(),
    ),
  ];

  @override
  ChatState build() {
    _aiService = ref.watch(aiServiceProvider);
    final role = ref.watch(sessionRoleProvider);
    if (_activeRole != role) {
      _requestGeneration++;
      _activeRole = role;
    }
    final existing = _messagesByRole.putIfAbsent(
      role,
      () => _welcomeMessages(role),
    );
    return ChatState(
      messages: List<ChatMessage>.unmodifiable(existing),
      isLoading: false,
    );
  }

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isLoading) return;

    final role = ref.read(sessionRoleProvider);
    final previousMessages = state.messages;
    final userMessage = ChatMessage(
      text: trimmed,
      isUser: true,
      timestamp: DateTime.now(),
    );

    final updatedWithUser = [...state.messages, userMessage];
    _messagesByRole[role] = updatedWithUser;

    // Immediately post user message and show loading indicator
    state = state.copyWith(messages: updatedWithUser, isLoading: true);

    await _generateReply(
      trimmed,
      _contextualPrompt(trimmed, role),
      role,
      previousMessages,
    );
  }

  Future<void> retryLastFailedMessage() async {
    if (state.isLoading) return;

    final role = ref.read(sessionRoleProvider);
    final messages = state.messages;
    final errorIndex = messages.lastIndexWhere(
      (message) => message.isError && message.retryPrompt != null,
    );
    if (errorIndex < 1 || !messages[errorIndex - 1].isUser) return;

    final failedMessage = messages[errorIndex];
    final userMessage = messages[errorIndex - 1];
    if (userMessage.text != failedMessage.retryPrompt) return;

    final previousMessages = messages.take(errorIndex - 1).toList();
    state = state.copyWith(isLoading: true);
    await _generateReply(
      failedMessage.retryPrompt!,
      _contextualPrompt(failedMessage.retryPrompt!, role),
      role,
      previousMessages,
      retryErrorIndex: errorIndex,
    );
  }

  String _contextualPrompt(String prompt, UserRole role) {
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

    // Strictly role-scoped: Father's private answers never enter Mother's prompt.
    final mcqSummary = ref
        .read(onboardingMcqProvider)
        .aiContextSummary(role: role, mode: activeMode);

    final contextPrefix =
        '[Context: Role=${role.label}, Partner=${activePartner.displayName()}/${activePartner.role}, OtherPartner=${otherPartner.displayName()}/${otherPartner.role}, Mode=${activeMode.title}, Stage=${stage.displayName}, $hintContext, OnboardingAnswers=$mcqSummary]';
    return '$contextPrefix $prompt';
  }

  Future<void> _generateReply(
    String userPrompt,
    String contextualPrompt,
    UserRole role,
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
      _messagesByRole[role] = updatedMessages;
      state = state.copyWith(messages: updatedMessages, isLoading: false);
    } on AiServiceException catch (error) {
      if (requestGeneration != _requestGeneration) return;
      _showError(
        error.message,
        userPrompt,
        role,
        retryErrorIndex: retryErrorIndex,
      );
    } on Exception {
      if (requestGeneration != _requestGeneration) return;
      _showError(
        'Something went wrong while contacting Gemini. Please try again.',
        userPrompt,
        role,
        retryErrorIndex: retryErrorIndex,
      );
    }
  }

  void _showError(
    String message,
    String userPrompt,
    UserRole role, {
    int? retryErrorIndex,
  }) {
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
    _messagesByRole[role] = updatedMessages;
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
    final role = ref.read(sessionRoleProvider);
    final welcome = _welcomeMessages(role);
    _messagesByRole[role] = welcome;
    state = ChatState(messages: welcome, isLoading: false);
  }
}

final chatProvider = NotifierProvider<ChatNotifier, ChatState>(() {
  return ChatNotifier();
});
