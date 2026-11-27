part of '../timeline_screen.dart';

class _TimelineChecklistCard extends ConsumerStatefulWidget {
  const _TimelineChecklistCard({
    required this.checklist,
    required this.completed,
    required this.doneCount,
    required this.totalCount,
    required this.stage,
    required this.language,
    required this.accent,
    required this.theme,
  });

  final AsyncValue<List<StageChecklistItem>> checklist;
  final Set<String> completed;
  final int doneCount;
  final int totalCount;
  final PregnancyStage stage;
  final AppLanguage language;
  final Color accent;
  final ThemeData theme;

  @override
  ConsumerState<_TimelineChecklistCard> createState() =>
      _TimelineChecklistCardState();
}

class _TimelineChecklistCardState
    extends ConsumerState<_TimelineChecklistCard> {
  bool _checklistExpanded = false;

  @override
  Widget build(BuildContext context) {
    final checklist = widget.checklist;
    final completed = widget.completed;
    final doneCount = widget.doneCount;
    final totalCount = widget.totalCount;
    final stage = widget.stage;
    final language = widget.language;
    final accent = widget.accent;
    final theme = widget.theme;
    final label = stage == PregnancyStage.plan
        ? 'Planning Checklist'
        : '${AppStrings.t(stage.displayName, language)} Checklist';

    return _timelineFlatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: _timelineHeadingStyle(theme))),
              Text(
                '$doneCount / $totalCount',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: totalCount == 0 ? 0 : doneCount / totalCount,
              minHeight: 5,
              backgroundColor: theme.colorScheme.outlineVariant,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 8),
          checklist.when(
            data: (items) {
              if (items.isEmpty) {
                return const Text(
                  'No checklist items configured for this stage and profile.',
                );
              }
              final visible = _checklistExpanded
                  ? items
                  : items.take(1).toList();
              return Column(
                children: [
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    alignment: Alignment.topCenter,
                    child: Column(
                      children: visible.map((item) {
                        final isDone = completed.contains(item.id);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isDone
                                  ? const Color(0xFFF0FDF4)
                                  : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isDone
                                    ? const Color(0xFFBBF7D0)
                                    : AppTheme.borderLight,
                              ),
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: isDone,
                                  visualDensity: VisualDensity.compact,
                                  activeColor: const Color(0xFF059669),
                                  onChanged: (_) => ref
                                      .read(completedChecklistProvider.notifier)
                                      .toggle(item.id),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12.5,
                                          decoration: isDone
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                      Text(
                                        item.description,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.volume_up_outlined,
                                    size: 18,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  tooltip: AppStrings.t('Read aloud', language),
                                  onPressed: () => ref
                                      .read(ttsServiceProvider)
                                      .speak(
                                        '${item.title}. ${item.description}',
                                        language,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  if (items.length > 1)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(
                          () => _checklistExpanded = !_checklistExpanded,
                        ),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        child: Text(
                          _checklistExpanded
                              ? 'Show less'
                              : 'View all (${items.length - 1})',
                        ),
                      ),
                    ),
                ],
              );
            },
            loading: () => const Text(
              'Loading checklist…',
              style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
            ),
            error: (error, stack) => Text('Failed to load checklist: $error'),
          ),
        ],
      ),
    );
  }
}
