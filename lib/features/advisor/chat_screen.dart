import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../couple/couple_hints_provider.dart';
import '../onboarding/mode_selection_state.dart';
import '../profile/profile_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';
import 'ai_provider.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _handleSubmitted([String? textOverride]) {
    final text = (textOverride ?? _textController.text).trim();
    if (text.isEmpty) return;

    if (textOverride == null) {
      _textController.clear();
    }
    ref.read(chatProvider.notifier).sendMessage(text);
    _scrollToBottom();
  }

  List<String> _getQuickPrompts(PregnancyStage stage, String partnerRole) {
    final stagePrompt = switch (stage) {
      PregnancyStage.trying => 'Tips for PCOS cycle fatigue & mood',
      PregnancyStage.plan => 'Preconception nutrition & habits for partners',
      PregnancyStage.pregnancy => 'Healthy ways to manage nausea & rest',
      PregnancyStage.postpartum =>
        'Postpartum recovery & emotional wellness check',
    };

    return [
      'How can I support my partner today?',
      'Questions for next doctor visit',
      'Feeling overwhelmed—help me unwind',
      stagePrompt,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatProvider);
    final couple = ref.watch(coupleProvider);
    final stage = ref.watch(stageProvider);
    final modeState = ref.watch(modeSelectionProvider);
    final hintsState = ref.watch(coupleHintsProvider);
    final theme = Theme.of(context);

    final activePartner = couple.activePartner;
    final otherPartner = couple.otherPartner;
    final activeMode = modeState.activeMode(stage);
    final activeHint = hintsState.activeSmartHint;

    final quickPrompts = _getQuickPrompts(stage, activePartner.role);

    // Scroll down when messages change or loading state toggles
    ref.listen<ChatState>(chatProvider, (previous, next) {
      if (previous?.messages.length != next.messages.length ||
          previous?.isLoading != next.isLoading) {
        _scrollToBottom();
      }
    });

    final itemCount = chatState.messages.length + (chatState.isLoading ? 1 : 0);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PreNest AI Emotional Advisor',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            Text(
              '${activePartner.name} (${activePartner.role}) • ${activeMode.badge}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: () {
              ref.read(coupleProvider.notifier).togglePartner();
            },
            icon: const Icon(Icons.switch_account_outlined, size: 14),
            label: Text(
              otherPartner.name,
              style: const TextStyle(fontSize: 11),
            ),
          ),
          IconButton(
            tooltip: 'Clear Chat',
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: () {
              ref.read(chatProvider.notifier).clearChat();
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Clinical safety disclaimer banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.55,
                ),
                border: Border(
                  bottom: BorderSide(
                    color: theme.colorScheme.outlineVariant,
                    width: 1,
                  ),
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 14,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Support & reassurance only — consult your doctor for medical advice or symptoms.',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Active Opted-in Partner Hint Banner (if active)
            if (activeHint != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF1F2),
                  border: Border(
                    bottom: BorderSide(color: Color(0xFFFDA4AF), width: 1),
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.favorite_rounded,
                          size: 15,
                          color: Color(0xFFE11D48),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Smart Hint from ${activeHint.fromPartnerName}: "${activeHint.hintText}"',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF9F1239),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],

            // Chat Messages List
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    itemCount: itemCount,
                    itemBuilder: (context, index) {
                      if (index == chatState.messages.length) {
                        return _buildLoadingBubble(theme);
                      }

                      final message = chatState.messages[index];
                      return _buildMessageBubble(context, message, theme);
                    },
                  ),
                ),
              ),
            ),

            // Quick Starter Prompt Chips Carousel
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: const Color(0xFFF8FAFC),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: quickPrompts.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final prompt = quickPrompts[idx];
                        return ActionChip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                            width: 1,
                          ),
                          label: Text(
                            prompt,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: chatState.isLoading
                              ? null
                              : () => _handleSubmitted(prompt),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),

            // Bottom Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(
                    color: theme.colorScheme.outlineVariant,
                    width: 1,
                  ),
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          focusNode: _focusNode,
                          textCapitalization: TextCapitalization.sentences,
                          maxLines: 4,
                          minLines: 1,
                          decoration: InputDecoration(
                            hintText: 'Ask PreNest anything...',
                            filled: true,
                            fillColor: theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.4),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(
                                color: theme.colorScheme.primary,
                                width: 1.5,
                              ),
                            ),
                          ),
                          onSubmitted: (_) => _handleSubmitted(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton.filled(
                        onPressed: chatState.isLoading
                            ? null
                            : () => _handleSubmitted(),
                        icon: const Icon(Icons.send_rounded, size: 20),
                        tooltip: 'Send message',
                        style: IconButton.styleFrom(
                          backgroundColor: theme.colorScheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.all(12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(
    BuildContext context,
    ChatMessage message,
    ThemeData theme,
  ) {
    final isUser = message.isUser;
    final isError = message.isError;
    final timeStr = TimeOfDay.fromDateTime(message.timestamp).format(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Column(
        crossAxisAlignment: isUser
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isUser) ...[
                CircleAvatar(
                  radius: 10,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Icon(
                    Icons.favorite,
                    size: 11,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'PreNest',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                timeStr,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant.withValues(
                    alpha: 0.7,
                  ),
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.78 > 480
                  ? 480
                  : MediaQuery.of(context).size.width * 0.78,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: isUser
                    ? theme.colorScheme.primary
                    : isError
                    ? theme.colorScheme.errorContainer
                    : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
                border: isUser
                    ? null
                    : Border.all(
                        color: isError
                            ? theme.colorScheme.error
                            : theme.colorScheme.outlineVariant,
                        width: 1,
                      ),
                boxShadow: isUser
                    ? [
                        BoxShadow(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.15,
                          ),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isUser || isError)
                    Text(
                      message.text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isUser
                            ? Colors.white
                            : theme.colorScheme.onErrorContainer,
                        height: 1.45,
                      ),
                    )
                  else
                    MarkdownBody(
                      data: message.text,
                      softLineBreak: true,
                      styleSheet: _assistantMarkdownStyle(theme),
                    ),
                  if (message.retryPrompt != null) ...[
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: ref.read(chatProvider).isLoading
                          ? null
                          : () => ref
                                .read(chatProvider.notifier)
                                .retryLastFailedMessage(),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Retry'),
                      style: TextButton.styleFrom(
                        foregroundColor: theme.colorScheme.onErrorContainer,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  MarkdownStyleSheet _assistantMarkdownStyle(ThemeData theme) {
    final bodyStyle = (theme.textTheme.bodyMedium ?? const TextStyle())
        .copyWith(color: const Color(0xFF0F172A), height: 1.45);
    final headingStyle = bodyStyle.copyWith(fontWeight: FontWeight.w700);
    final headingPadding = const EdgeInsets.only(bottom: 4);

    return MarkdownStyleSheet.fromTheme(theme).copyWith(
      p: bodyStyle,
      pPadding: const EdgeInsets.only(bottom: 8),
      h1: headingStyle.copyWith(fontSize: (bodyStyle.fontSize ?? 14) + 2),
      h1Padding: headingPadding,
      h2: headingStyle.copyWith(fontSize: (bodyStyle.fontSize ?? 14) + 1),
      h2Padding: headingPadding,
      h3: headingStyle,
      h3Padding: headingPadding,
      h4: headingStyle,
      h4Padding: headingPadding,
      h5: headingStyle,
      h5Padding: headingPadding,
      h6: headingStyle,
      h6Padding: headingPadding,
      em: bodyStyle.copyWith(fontStyle: FontStyle.italic),
      strong: headingStyle,
      listBullet: bodyStyle,
      listIndent: 20,
      listBulletPadding: const EdgeInsets.only(right: 6),
      blockSpacing: 6,
    );
  }

  Widget _buildLoadingBubble(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 10,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(
                  Icons.favorite,
                  size: 11,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'PreNest is thinking...',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(4),
                bottomRight: Radius.circular(16),
              ),
              border: Border.all(
                color: theme.colorScheme.outlineVariant,
                width: 1,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Thinking...',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
