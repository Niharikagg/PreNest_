import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  const ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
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
  late final AiService _aiService;
  final Map<UserRole, List<ChatMessage>> _messagesByRole = {};

  static List<ChatMessage> _welcomeMessages(UserRole role) => [
    ChatMessage(
      text: role.isMother
          ? "Hello! I'm PreNest, your private emotional companion and health guide. Your chats stay strictly private to your Mother profile. What's on your mind today?"
          : "Hello! I'm PreNest, your private partner support companion. Your chats stay strictly private to your Father profile. How can I support you today?",
      isUser: false,
      timestamp: DateTime.now(),
    ),
  ];

  @override
  ChatState build() {
    _aiService = ref.watch(aiServiceProvider);
    final role = ref.watch(sessionRoleProvider);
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
    final userMessage = ChatMessage(
      text: trimmed,
      isUser: true,
      timestamp: DateTime.now(),
    );

    final updatedWithUser = [...state.messages, userMessage];
    _messagesByRole[role] = updatedWithUser;

    // Immediately post user message and show loading indicator
    state = state.copyWith(messages: updatedWithUser, isLoading: true);

    // Read active context without showing prefix in the UI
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
    final invisiblePrompt = '$contextPrefix $trimmed';

    try {
      final reply = await _aiService.sendMessage(invisiblePrompt);
      final aiMessage = ChatMessage(
        text: reply,
        isUser: false,
        timestamp: DateTime.now(),
      );

      final updated = [...updatedWithUser, aiMessage];
      _messagesByRole[role] = updated;
      state = state.copyWith(messages: updated, isLoading: false);
    } catch (_) {
      final fallbackMessage = ChatMessage(
        text: "I'm here for you, but I had trouble processing that just now. Please try again in a moment. Always consult your doctor for medical advice or urgent concerns.",
        isUser: false,
        timestamp: DateTime.now(),
      );

      final updated = [...updatedWithUser, fallbackMessage];
      _messagesByRole[role] = updated;
      state = state.copyWith(messages: updated, isLoading: false);
    }
  }

  void clearChat() {
    final role = ref.read(sessionRoleProvider);
    final welcome = _welcomeMessages(role);
    _messagesByRole[role] = welcome;
    state = ChatState(messages: welcome, isLoading: false);
  }
}

final chatProvider = NotifierProvider<ChatNotifier, ChatState>(() {
  return ChatNotifier();
});
