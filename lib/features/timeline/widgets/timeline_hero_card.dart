part of '../timeline_screen.dart';

class _TimelineHeroCard extends ConsumerStatefulWidget {
  const _TimelineHeroCard({
    required this.partner,
    required this.activeName,
    required this.otherName,
    required this.mode,
    required this.cycle,
    required this.modeState,
    required this.entry,
    required this.postpartum,
    required this.language,
    required this.accent,
    required this.doneCount,
    required this.totalCount,
    required this.progress,
    required this.theme,
  });

  final PartnerProfile partner;
  final String activeName;
  final String otherName;
  final PreNestMode mode;
  final CycleTrackerState cycle;
  final ModeSelectionState modeState;
  final EntryState entry;
  final PostpartumState postpartum;
  final AppLanguage language;
  final Color accent;
  final int doneCount;
  final int totalCount;
  final double progress;
  final ThemeData theme;

  @override
  ConsumerState<_TimelineHeroCard> createState() => _TimelineHeroCardState();
}

class _TimelineHeroCardState extends ConsumerState<_TimelineHeroCard> {
  bool _heroExpanded = false;

  @override
  Widget build(BuildContext context) {
    final partner = widget.partner;
    final activeName = widget.activeName;
    final otherName = widget.otherName;
    final mode = widget.mode;
    final cycle = widget.cycle;
    final modeState = widget.modeState;
    final entry = widget.entry;
    final postpartum = widget.postpartum;
    final language = widget.language;
    final accent = widget.accent;
    final doneCount = widget.doneCount;
    final totalCount = widget.totalCount;
    final progress = widget.progress;
    final theme = widget.theme;
    final paired = entry.isPaired;

    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: 0.14),
              const Color(0xFFFFF1F4),
              Colors.white,
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  child: Text(
                    partner.initials,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        partner.role,
                        style: TextStyle(fontSize: 11, color: accent),
                      ),
                    ],
                  ),
                ),
                if (mode != PreNestMode.periodTracker)
                  IconButton(
                    tooltip: 'Switch partner',
                    visualDensity: VisualDensity.compact,
                    onPressed: () =>
                        ref.read(coupleProvider.notifier).togglePartner(),
                    icon: const Icon(Icons.switch_account_outlined),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              TimelineScreen._getGestationalMilestoneTitle(
                mode,
                cycle,
                postpartum,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
            Text(
              TimelineScreen._getGestationalMilestoneSubtitle(
                mode,
                modeState,
                cycle,
                postpartum,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.textDark.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 6),
            TimelineScreen._getGestationalBadge(
              mode,
              accent,
              cycle: cycle,
              postpartumState: postpartum,
            ),
            if (mode == PreNestMode.periodTracker) ...[
              const SizedBox(height: 10),
              _CyclePhaseAdviceCard(cycle: cycle, accent: accent),
            ] else ...[
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 16,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        TimelineScreen._getPartnerSupportCue(mode),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: paired ? const Color(0xFFF0FDF4) : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: paired
                        ? const Color(0xFFBBF7D0)
                        : Colors.grey.shade300,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      paired ? Icons.favorite_rounded : Icons.person_outline,
                      size: 15,
                      color: paired
                          ? const Color(0xFF16A34A)
                          : Colors.grey.shade600,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        paired ? 'Paired with $otherName • Sync Active' : 'Individual Mode • Tap to connect partner anytime',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: paired
                              ? const Color(0xFF15803D)
                              : Colors.grey.shade700,
                        ),
                      ),
                    ),
                    if (!paired)
                      TextButton(
                        onPressed: () => context.push('/onboarding'),
                        child: const Text('Pair'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.t('Stage Checklist Progress', language),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '$doneCount / $totalCount',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: theme.colorScheme.outlineVariant,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
            ],
            InkWell(
              onTap: () => setState(() => _heroExpanded = !_heroExpanded),
              child: Row(
                children: [
                  const Text(
                    'Journey details',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  Icon(
                    _heroExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: AppTheme.textMuted,
                  ),
                ],
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: _heroExpanded
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (paired && mode != PreNestMode.periodTracker)
                          Text(
                            'Partner code: ${entry.partnerCode ?? "PN2026"}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        if (modeState.timelineOrMilestoneNote?.isNotEmpty ??
                            false)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  modeState.timelineOrMilestoneNote!,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    context.push('/onboarding/mode'),
                                child: const Text('Edit Mode'),
                              ),
                            ],
                          ),
                        if (mode == PreNestMode.periodTracker &&
                            modeState.irregularCycleMode)
                          TextButton.icon(
                            onPressed: () => context.push('/cycle'),
                            icon: const Icon(
                              Icons.water_drop_rounded,
                              size: 15,
                            ),
                            label: const Text(
                              'PCOD/PCOS Irregular Cycle Mode Active',
                            ),
                          ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _CyclePhaseAdviceCard extends StatelessWidget {
  const _CyclePhaseAdviceCard({required this.cycle, required this.accent});

  final CycleTrackerState cycle;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final (phase, advice) = switch (cycle.currentCyclePhase) {
      'Menstrual phase' => (
        'Menstrual',
        'Rest if you’re tired, use heat for cramps, and eat iron-rich foods.',
      ),
      'Follicular phase' => (
        'Follicular',
        'If your energy picks up, use it for focused work or more challenging workouts.',
      ),
      'Around ovulation' => (
        'Ovulation',
        'Keep up your usual routine and stay hydrated. If avoiding pregnancy, use contraception throughout the cycle.',
      ),
      _ => (
        'Luteal',
        'If you feel more tired or irritable, allow extra sleep and try regular meals and gentle movement.',
      ),
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.tips_and_updates_outlined, size: 18, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$phase phase • Cycle day ${cycle.currentCycleDay}',
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  advice,
                  style: const TextStyle(fontSize: 12, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
