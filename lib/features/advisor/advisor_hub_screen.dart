import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../guides/guides_screen.dart';
import 'ai_provider.dart';
import 'chat_screen.dart';

enum _AdvisorTab { aiAdvisor, guides }

/// Lightweight 2-tab **Advisor** hub combining the private role-aware AI Advisor
/// chat and searchable clinical Articles & Guides.
class AdvisorHubScreen extends ConsumerStatefulWidget {
  const AdvisorHubScreen({super.key});

  @override
  ConsumerState<AdvisorHubScreen> createState() => _AdvisorHubScreenState();
}

class _AdvisorHubScreenState extends ConsumerState<AdvisorHubScreen> {
  _AdvisorTab _activeTab = _AdvisorTab.aiAdvisor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ColoredBox(
      color: colorScheme.surfaceContainerLow,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Row(
                  children: [
                    Expanded(
                      child: SegmentedButton<_AdvisorTab>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment<_AdvisorTab>(
                            value: _AdvisorTab.aiAdvisor,
                            icon: Icon(Icons.auto_awesome_outlined, size: 16),
                            label: Text(
                              'AI Advisor',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<_AdvisorTab>(
                            value: _AdvisorTab.guides,
                            icon: Icon(Icons.menu_book_outlined, size: 16),
                            label: Text(
                              'Articles & Guides',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: {_activeTab},
                        onSelectionChanged: (selection) {
                          setState(() => _activeTab = selection.first);
                        },
                      ),
                    ),
                    if (_activeTab == _AdvisorTab.aiAdvisor) ...[
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Clear Chat',
                        icon: Icon(
                          Icons.refresh_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        onPressed: () {
                          ref.read(chatProvider.notifier).clearChat();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: _activeTab == _AdvisorTab.aiAdvisor
                ? const ChatScreen(embedded: true)
                : const GuidesScreen(embedded: true),
          ),
        ],
      ),
    );
  }
}
