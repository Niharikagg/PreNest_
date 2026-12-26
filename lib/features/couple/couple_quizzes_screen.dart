import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../onboarding/entry_state.dart';
import '../profile/profile_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';
import 'couple_hints_provider.dart';

class CoupleQuizzesScreen extends ConsumerStatefulWidget {
  const CoupleQuizzesScreen({super.key});

  @override
  ConsumerState<CoupleQuizzesScreen> createState() =>
      _CoupleQuizzesScreenState();
}

class _CoupleQuizzesScreenState extends ConsumerState<CoupleQuizzesScreen> {
  // Check-in quiz state (10-question opt-in hints quiz starts empty)
  bool _optInToSendHint = false;
  bool _justSubmittedCheckIn = false;

  // Selected stage filter for quizzes
  PregnancyStage? _filterStage;

  @override
  Widget build(BuildContext context) {
    final couple = ref.watch(coupleProvider);
    final currentStage = ref.watch(stageProvider);
    final hintsState = ref.watch(coupleHintsProvider);
    final activePartner = couple.activePartner;
    final otherPartnerLabel = couple.otherPartner.displayName();
    final theme = Theme.of(context);

    final activeHint = hintsState.activeSmartHint;
    final effectiveStage = _filterStage ?? currentStage;

    // Filter quiz questions for the selected stage
    final stageQuestions = kCoupleQuizCatalog
        .where((q) => q.stage == effectiveStage)
        .toList();

    // Filter checkup reminders (null stage applies to all stages)
    final stageCheckups = hintsState.checkupReminders.where((c) {
      return c.stage == null || c.stage == currentStage;
    }).toList();

    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLow,
      appBar: AppBar(
        backgroundColor: colorScheme.surfaceContainerLow,
        elevation: 0,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: colorScheme.surface.withValues(alpha: 0),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Couple Quizzes & Smart Hints',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            Text(
              '${activePartner.displayName(fallback: couple.role.label)} (${couple.role.label}) • ${couple.coupleName}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // 1. Active Smart Hint Card (if present)
              if (activeHint != null) ...[
                _buildActiveHintBanner(
                  context,
                  activeHint,
                  activePartner,
                  theme,
                ),
                const SizedBox(height: 14),
              ],

              // 2. Interactive 10-Question Daily Opt-In Couple Hints Quiz
              _buildOptInHintsQuizCard(
                context: context,
                hintsState: hintsState,
                activePartner: activePartner,
                otherPartnerLabel: otherPartnerLabel,
                otherRolePronoun: couple.role.isMother ? 'him' : 'her',
                theme: theme,
              ),

              if (hintsState.sentHintsHistory.isNotEmpty) ...[
                const SizedBox(height: 14),
                _buildSentHintsHistoryCard(
                  hintsHistory: hintsState.sentHintsHistory,
                  otherPartnerLabel: otherPartnerLabel,
                  theme: theme,
                ),
              ],

              const SizedBox(height: 18),

              // 3. Shared Checkup & Helping Reminders Section
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: theme.colorScheme.outlineVariant,
                    width: 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: const Color(0xFFE0F2FE),
                                child: const Icon(
                                  Icons.checklist_rtl_rounded,
                                  size: 18,
                                  color: Color(0xFF0284C7),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Shared Checkup & Helping Reminders',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.add_circle_outline,
                              size: 20,
                            ),
                            color: const Color(0xFFE83E62),
                            tooltip: 'Add reminder',
                            onPressed: () =>
                                _showAddCheckupDialog(context, currentStage),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Visible for both partners to coordinate visits, record filing, and shared care.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (stageCheckups.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(16.0),
                          child: Center(
                            child: Text(
                              'No checkup reminders currently set.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        )
                      else
                        ...stageCheckups.map((checkup) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: checkup.isCompleted
                                  ? const Color(0xFFF8FAFC)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: checkup.isCompleted
                                    ? const Color(0xFFBBF7D0)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: CheckboxListTile(
                              dense: true,
                              value: checkup.isCompleted,
                              activeColor: const Color(0xFF059669),
                              onChanged: (_) {
                                ref
                                    .read(coupleHintsProvider.notifier)
                                    .toggleCheckupReminder(checkup.id);
                              },
                              title: Text(
                                checkup.title,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  decoration: checkup.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: checkup.isCompleted
                                      ? const Color(0xFF64748B)
                                      : const Color(0xFF0F172A),
                                ),
                              ),
                              subtitle: Text(
                                checkup.category,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              secondary: IconButton(
                                icon: const Icon(Icons.close, size: 16),
                                color: Colors.grey.shade400,
                                onPressed: () {
                                  ref
                                      .read(coupleHintsProvider.notifier)
                                      .deleteCheckupReminder(checkup.id);
                                },
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // 4. Stage-Matched Couple Quizzes & Myth-Busters (10 Questions, Redoable)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mode-Curated Quiz (10 Questions)',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          '${stageQuestions.where((q) => hintsState.quizAnswers.containsKey(q.id)).length} of ${stageQuestions.length} answered • Redoable daily',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (stageQuestions.any(
                    (q) => hintsState.quizAnswers.containsKey(q.id),
                  ))
                    TextButton.icon(
                      key: const ValueKey('mode-quiz-reset-button'),
                      onPressed: () {
                        ref
                            .read(coupleHintsProvider.notifier)
                            .resetStageQuiz(effectiveStage);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: Duration(seconds: 2),
                            content: Text('Quiz reset — ready to retake!'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Retake'),
                    ),
                  DropdownButton<PregnancyStage>(
                    value: effectiveStage,
                    underline: const SizedBox(),
                    items: PregnancyStage.values.map((s) {
                      return DropdownMenuItem(
                        value: s,
                        child: Text(
                          s.displayName,
                          style: const TextStyle(fontSize: 13),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _filterStage = val;
                        });
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),

              ...stageQuestions.map((q) {
                final answeredIndex = hintsState.quizAnswers[q.id];
                return _buildQuizQuestionCard(context, q, answeredIndex, theme);
              }),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptInHintsQuizCard({
    required BuildContext context,
    required CoupleHintsState hintsState,
    required PartnerProfile activePartner,
    required String otherPartnerLabel,
    required String otherRolePronoun,
    required ThemeData theme,
  }) {
    final colorScheme = theme.colorScheme;
    final answeredCount = hintsState.hintQuizAnswers.length;
    final totalCount = kOptInHintsQuizCatalog.length;
    final progress = totalCount == 0 ? 0.0 : answeredCount / totalCount;
    final completedToday = hintsState.isDailyQuizCompletedToday;
    final statusBadgeText = completedToday
        ? 'Completed today — Retake anytime'
        : "Today's quiz ready";
    final previewText = ref
        .read(coupleHintsProvider.notifier)
        .buildHintPreview(
          answers: hintsState.hintQuizAnswers,
          role: activePartner.role,
        );

    return Card(
      key: const ValueKey('opt-in-hints-10q-card'),
      elevation: 0,
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  key: const ValueKey('daily-checkin-quiz-badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Daily Check-In Quiz',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  key: const ValueKey('daily-checkin-quiz-status'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: completedToday
                        ? colorScheme.secondaryContainer
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    statusBadgeText,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: completedToday
                          ? colorScheme.onSecondaryContainer
                          : colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.volunteer_activism_outlined,
                    size: 20,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Opt-in Couple Hints Quiz (10 Questions)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$answeredCount of $totalCount answered • Redo anytime to send a fresh hint',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (answeredCount > 0 || completedToday)
                  TextButton.icon(
                    key: const ValueKey('daily-quiz-retake-button'),
                    onPressed: () {
                      ref
                          .read(coupleHintsProvider.notifier)
                          .startFreshDailyQuiz();
                      setState(() {
                        _justSubmittedCheckIn = false;
                        _optInToSendHint = false;
                      });
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(completedToday ? 'Retake Quiz' : 'Reset'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
              ),
            ),
            const SizedBox(height: 14),
            ...kOptInHintsQuizCatalog.map((q) {
              final selectedIdx = hintsState.hintQuizAnswers[q.id];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      q.question,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: List.generate(q.options.length, (idx) {
                        final isSelected = selectedIdx == idx;
                        return ChoiceChip(
                          label: Text(q.options[idx]),
                          selected: isSelected,
                          selectedColor: colorScheme.primaryContainer,
                          backgroundColor: colorScheme.surfaceContainerLow,
                          side: BorderSide(
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.outlineVariant,
                          ),
                          labelStyle: theme.textTheme.bodySmall?.copyWith(
                            color: isSelected
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurface,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                          onSelected: (_) {
                            ref
                                .read(coupleHintsProvider.notifier)
                                .answerHintQuizQuestion(q.id, idx);
                            setState(() => _justSubmittedCheckIn = false);
                          },
                        );
                      }),
                    ),
                  ],
                ),
              );
            }),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: SwitchListTile(
                key: const ValueKey('send-gentle-hint-switch'),
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  _optInToSendHint
                      ? Icons.share_outlined
                      : Icons.lock_outline_rounded,
                  size: 18,
                  color: _optInToSendHint
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  'Send a gentle hint to $otherRolePronoun?',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  _optInToSendHint
                      ? 'Opted in: shares a supportive cue in $otherPartnerLabel\'s Notifications → Hints without exposing raw answers.'
                      : 'Private: answers stay on your device only.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                value: _optInToSendHint,
                onChanged: (val) => setState(() => _optInToSendHint = val),
              ),
            ),
            if (_optInToSendHint && answeredCount > 0) ...[
              const SizedBox(height: 10),
              Container(
                key: const ValueKey('hint-cue-preview-card'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.visibility_outlined,
                          size: 15,
                          color: colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Preview of supportive cue (raw answers stay private)',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      previewText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('submit-daily-hints-quiz-button'),
                onPressed: answeredCount == 0
                    ? null
                    : () {
                        final savedHint = ref
                            .read(coupleHintsProvider.notifier)
                            .submitHintsQuiz(
                              fromPartnerId: activePartner.id,
                              fromPartnerName: activePartner.name,
                              optInToSendHint: _optInToSendHint,
                              role: activePartner.role,
                            );
                        if (savedHint != null) {
                          ref
                              .read(entryProvider.notifier)
                              .syncCurrentMotherSnapshot();
                        }
                        setState(() => _justSubmittedCheckIn = true);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            content: Text(
                              _optInToSendHint
                                  ? 'Gentle cue sent to $otherPartnerLabel\'s Notifications → Hints!'
                                  : 'Quiz answers saved privately on this device.',
                            ),
                          ),
                        );
                      },
                icon: const Icon(Icons.send_rounded, size: 16),
                label: Text(
                  _optInToSendHint
                      ? 'Submit & Send Gentle Hint ($answeredCount/$totalCount)'
                      : 'Save Privately ($answeredCount/$totalCount)',
                ),
              ),
            ),
            if (_justSubmittedCheckIn) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 16,
                          color: colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _optInToSendHint
                                ? 'Smart cue saved & synced to $otherPartnerLabel\'s Notifications → Hints.'
                                : 'Saved privately — your partner will not see these answers.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const ValueKey('redo-to-send-hint-button'),
                        onPressed: () {
                          ref
                              .read(coupleHintsProvider.notifier)
                              .startFreshDailyQuiz();
                          setState(() {
                            _justSubmittedCheckIn = false;
                            _optInToSendHint = true;
                          });
                        },
                        icon: const Icon(Icons.replay_rounded, size: 16),
                        label: const Text('Redo to Send a Hint'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSentHintsHistoryCard({
    required List<SmartPartnerHint> hintsHistory,
    required String otherPartnerLabel,
    required ThemeData theme,
  }) {
    final colorScheme = theme.colorScheme;
    return Card(
      key: const ValueKey('sent-hints-history-card'),
      elevation: 0,
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.history_rounded,
                  size: 18,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sent Opt-In Hints (${hintsHistory.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Preserved when you retake the quiz so $otherPartnerLabel never misses a cue.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            ...hintsHistory.take(5).map((hint) {
              final timeStr = TimeOfDay.fromDateTime(hint.createdAt)
                  .format(context);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hint.hintText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${hint.createdAt.day}/${hint.createdAt.month}/${hint.createdAt.year} • $timeStr • ${hint.isAcknowledged ? 'Read' : 'Sent'}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveHintBanner(
    BuildContext context,
    SmartPartnerHint activeHint,
    PartnerProfile activePartner,
    ThemeData theme,
  ) {
    final colorScheme = theme.colorScheme;
    final isFromSelf = activeHint.fromPartnerId == activePartner.id;

    return Card(
      elevation: 0,
      color: colorScheme.primaryContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.primary, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isFromSelf
                        ? 'Your Active Smart Hint for Partner'
                        : 'Gentle Hint from ${activeHint.fromPartnerName}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  color: colorScheme.onPrimaryContainer,
                  tooltip: 'Dismiss hint',
                  onPressed: () {
                    ref.read(coupleHintsProvider.notifier).clearActiveHint();
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              activeHint.hintText,
              style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.4,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.privacy_tip_outlined,
                  size: 12,
                  color: colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    isFromSelf
                        ? 'Derived from your opt-in check-in to guide your partner gently'
                        : 'Opted-in supportive nudge to make caring effortless',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontStyle: FontStyle.italic,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuizQuestionCard(
    BuildContext context,
    CoupleQuizQuestion question,
    int? selectedOptionIndex,
    ThemeData theme,
  ) {
    final hasAnswered = selectedOptionIndex != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: question.isMythBuster
                        ? const Color(0xFFFEF3C7)
                        : const Color(0xFFFFE9EF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    question.isMythBuster ? 'Myth-Buster' : 'Couple Insight',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: question.isMythBuster
                          ? const Color(0xFFB45309)
                          : const Color(0xFFE83E62),
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  question.stage.displayName,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              question.question,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            ...List.generate(question.options.length, (idx) {
              final isSelected = selectedOptionIndex == idx;
              final isCorrect = question.correctIndex == idx;

              Color borderColor = const Color(0xFFE2E8F0);
              Color bgColor = Colors.white;

              if (hasAnswered) {
                if (question.isMythBuster) {
                  if (isCorrect) {
                    borderColor = const Color(0xFF16A34A);
                    bgColor = const Color(0xFFF0FDF4);
                  } else if (isSelected && !isCorrect) {
                    borderColor = const Color(0xFFDC2626);
                    bgColor = const Color(0xFFFEF2F2);
                  }
                } else if (isSelected) {
                  borderColor = theme.colorScheme.primary;
                  bgColor = theme.colorScheme.primaryContainer.withValues(
                    alpha: 0.3,
                  );
                }
              }

              return InkWell(
                onTap: () {
                  ref
                      .read(coupleHintsProvider.notifier)
                      .answerQuizQuestion(question.id, idx);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor, width: 1.2),
                    color: bgColor,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        size: 16,
                        color: isSelected
                            ? theme.colorScheme.primary
                            : Colors.grey,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          question.options[idx],
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                      if (hasAnswered && question.isMythBuster && isCorrect)
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: Color(0xFF16A34A),
                        ),
                    ],
                  ),
                ),
              );
            }),
            if (hasAnswered && question.explanation.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 16,
                      color: Color(0xFFE83E62),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        question.explanation,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showAddCheckupDialog(
    BuildContext context,
    PregnancyStage currentStage,
  ) {
    final titleController = TextEditingController();
    String category = 'Checkup Prep';

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Add Shared Reminder'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(
                      labelText: 'Task / Reminder',
                      hintText: 'e.g., Bring scan file, evening walk check',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: const [
                      DropdownMenuItem(
                        value: 'Checkup Prep',
                        child: Text('Checkup Prep'),
                      ),
                      DropdownMenuItem(
                        value: 'Shared Medicine Check',
                        child: Text('Shared Medicine Check'),
                      ),
                      DropdownMenuItem(
                        value: 'Supportive Check-in',
                        child: Text('Supportive Check-in'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          category = val;
                        });
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (titleController.text.trim().isNotEmpty) {
                      ref
                          .read(coupleHintsProvider.notifier)
                          .addCheckupReminder(
                            title: titleController.text.trim(),
                            category: category,
                            stage: currentStage,
                          );
                    }
                    Navigator.of(dialogCtx).pop();
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
