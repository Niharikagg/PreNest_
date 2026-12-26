import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../couple/couple_hints_provider.dart';
import '../couple/couple_quizzes_card.dart';
import '../couple/partner_story_cards.dart';
import '../insights/mood_state_insight_card.dart';
import '../onboarding/entry_state.dart';
import '../profile/profile_provider.dart';
import '../reminders/medicine_reminders_provider.dart';
import '../security/privacy_sync_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';

/// **Together** tab housing opt-in Couple Hints (10-question quiz),
/// mode-curated Quizzes (10-question quiz for the active mode),
/// and Shared Reminders (For Her / For Him × Medicine / Vaccine / Checkup).
class TogetherScreen extends ConsumerStatefulWidget {
  const TogetherScreen({super.key});

  @override
  ConsumerState<TogetherScreen> createState() => _TogetherScreenState();
}

class _TogetherScreenState extends ConsumerState<TogetherScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final language = ref.watch(languageProvider);
    final couple = ref.watch(coupleProvider);
    final stage = ref.watch(stageProvider);
    final lock = ref.watch(privacySyncProvider);
    final hints = ref.watch(coupleHintsProvider);
    final reminders = ref.watch(medicineRemindersProvider);

    final partner = couple.activePartner;
    final other = couple.otherPartner;
    final otherName = other.name.trim().isEmpty ? 'Partner' : other.name.trim();

    final activeHint =
        (lock.shareQuizPartnerHints ||
            hints.activeSmartHint?.fromPartnerId == partner.id)
        ? hints.activeSmartHint
        : null;

    final pendingCheckups = hints.checkupReminders
        .where(
          (checkup) =>
              !checkup.isCompleted &&
              (checkup.stage == null || checkup.stage == stage),
        )
        .length;

    final relevantReminders = reminders
        .where((r) => r.stageScope == null || r.stageScope == stage)
        .toList();
    final takenCount = relevantReminders.where((r) => r.takenToday).length;

    return ColoredBox(
      color: colorScheme.surfaceContainerLow,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Text(
                AppStrings.t('Together', language),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Opt-in couple hints, 10-question quizzes & shared reminders.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),

              // 1. Opt-in Couple Hints & Mode-Curated 10-Question Quizzes
              CoupleQuizzesCard(
                language: language,
                partnerName: otherName,
                activePartnerId: partner.id,
                pendingCount: pendingCheckups,
                activeHint: activeHint,
                isCompletedToday: hints.isDailyQuizCompletedToday,
                sentHintsCount: hints.sentHintsHistory.length,
              ),
              const SizedBox(height: 14),
              PartnerStoryCards(stage: stage, showHeader: true),
              const SizedBox(height: 14),
              const PartnerSupportInsightCard(),
              const SizedBox(height: 18),

              // 2. Shared Reminders Card (For Her / For Him × Medicine / Vaccine / Checkup)
              _buildSharedRemindersCard(
                context: context,
                theme: theme,
                colorScheme: colorScheme,
                language: language,
                stage: stage,
                relevantReminders: relevantReminders,
                takenCount: takenCount,
              ),
              // 3. Partner Period Lab View shortcut (Period mode only)
              if (stage != PregnancyStage.pregnancy) ...[
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  color: AppTheme.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.people_alt_outlined,
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                    title: Text(
                      'Partner Period Lab View',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      'Grant or view explicit partner access for lab summaries.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    onTap: () => context.push('/partner-view'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSharedRemindersCard({
    required BuildContext context,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required AppLanguage language,
    required PregnancyStage stage,
    required List<MedicineReminder> relevantReminders,
    required int takenCount,
  }) {
    return Card(
      key: const ValueKey('together-shared-reminders-card'),
      elevation: 0,
      color: AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.medication_outlined,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.t('Reminders', language),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$takenCount of ${relevantReminders.length} done • Synced for Her & Him',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Open all reminders',
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onPressed: () => context.push('/reminders'),
                ),
              ],
            ),
            if (relevantReminders.isNotEmpty) ...[
              const SizedBox(height: 10),
              Divider(height: 1, color: colorScheme.outlineVariant),
              const SizedBox(height: 6),
              ...relevantReminders.take(3).map((r) {
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: IconButton(
                    icon: Icon(
                      r.takenToday
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: r.takenToday
                          ? colorScheme.primary
                          : colorScheme.outline,
                      size: 20,
                    ),
                    onPressed: () {
                      ref
                          .read(medicineRemindersProvider.notifier)
                          .toggleTaken(r.id);
                      ref
                          .read(entryProvider.notifier)
                          .syncCurrentMotherSnapshot();
                    },
                  ),
                  title: Text(
                    r.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                      decoration: r.takenToday
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  subtitle: Text(
                    'For ${r.forPartner} • ${r.category} • ${r.displayScheduleLabel}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }),
            ],
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const ValueKey('together-add-reminder-button'),
              onPressed: () => _showAddSharedReminderSheet(context, stage),
              icon: const Icon(Icons.add_alarm_outlined, size: 18),
              label: const Text('Add Reminder'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddSharedReminderSheet(
    BuildContext context,
    PregnancyStage stage,
  ) async {
    int step = 1;
    String forPartner = 'Her';
    String category = 'Medicine';
    final titleController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    TimeOfDay selectedTime = const TimeOfDay(hour: 9, minute: 0);
    String frequency = 'daily';
    final Set<int> selectedDays = <int>{};

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final colorScheme = theme.colorScheme;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final combined = DateTime(
              selectedDate.year,
              selectedDate.month,
              selectedDate.day,
              selectedTime.hour,
              selectedTime.minute,
            );
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Add Shared Reminder (Step $step of 3)',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (step == 1) ...[
                      Text(
                        'Step 1: Who is this reminder for?',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('For Her'),
                            selected: forPartner == 'Her',
                            onSelected: (_) =>
                                setSheetState(() => forPartner = 'Her'),
                          ),
                          ChoiceChip(
                            label: const Text('For Him'),
                            selected: forPartner == 'Him',
                            onSelected: (_) =>
                                setSheetState(() => forPartner = 'Him'),
                          ),
                          if (stage == PregnancyStage.postpartum)
                            ChoiceChip(
                              key: const ValueKey(
                                'together-reminder-for-baby-chip',
                              ),
                              label: const Text('For Baby'),
                              selected: forPartner == 'Baby',
                              onSelected: (_) =>
                                  setSheetState(() => forPartner = 'Baby'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: () => setSheetState(() => step = 2),
                        child: const Text('Next: Choose Category'),
                      ),
                    ] else if (step == 2) ...[
                      Text(
                        'Step 2: Choose category',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: const ['Medicine', 'Vaccine', 'Checkup']
                            .map(
                              (cat) => ChoiceChip(
                                label: Text(cat),
                                selected: category == cat,
                                onSelected: (_) =>
                                    setSheetState(() => category = cat),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          OutlinedButton(
                            onPressed: () => setSheetState(() => step = 1),
                            child: const Text('Back'),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              onPressed: () => setSheetState(() => step = 3),
                              child: const Text('Next: Title & Time'),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Text(
                        'For $forPartner • $category',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: titleController,
                        decoration: InputDecoration(
                          labelText: 'Title',
                          hintText: category == 'Medicine'
                              ? 'e.g., Iron, Calcium or Vitamin D'
                              : category == 'Vaccine'
                              ? (forPartner == 'Baby'
                                    ? 'e.g., BCG / OPV-0 / 6-Week UIP Vaccine'
                                    : 'e.g., Tdap / Flu Shot')
                              : 'e.g., Postnatal / Pediatric Checkup',
                        ),
                      ),
                      if (category == 'Medicine') ...[
                        const SizedBox(height: 12),
                        Text(
                          'Schedule',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<String>(
                            key: const ValueKey(
                              'together-medicine-frequency-toggle',
                            ),
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment<String>(
                                value: 'daily',
                                label: Text('Daily'),
                              ),
                              ButtonSegment<String>(
                                value: 'weekly',
                                label: Text('Days of week'),
                              ),
                            ],
                            selected: {frequency},
                            onSelectionChanged: (selection) {
                              setSheetState(() {
                                frequency = selection.first;
                              });
                            },
                          ),
                        ),
                        if (frequency == 'weekly') ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: List.generate(7, (index) {
                              final dayNumber = index + 1; // 1 = Mon … 7 = Sun
                              final isSelected = selectedDays.contains(
                                dayNumber,
                              );
                              return FilterChip(
                                key: ValueKey(
                                  'together-medicine-day-$dayNumber',
                                ),
                                showCheckmark: false,
                                selected: isSelected,
                                selectedColor: colorScheme.primaryContainer,
                                backgroundColor: colorScheme.surface,
                                side: BorderSide(
                                  color: isSelected
                                      ? colorScheme.primary
                                      : colorScheme.outlineVariant,
                                ),
                                label: Text(
                                  kWeekdayChipLetters[index],
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: isSelected
                                        ? colorScheme.onPrimaryContainer
                                        : colorScheme.onSurface,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                ),
                                onSelected: (selected) {
                                  setSheetState(() {
                                    if (selected) {
                                      selectedDays.add(dayNumber);
                                    } else {
                                      selectedDays.remove(dayNumber);
                                    }
                                  });
                                },
                              );
                            }),
                          ),
                          if (selectedDays.isEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Select at least 1 day of the week.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.error,
                              ),
                            ),
                          ],
                        ],
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (category != 'Medicine') ...[
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.calendar_today,
                                  size: 16,
                                ),
                                label: Text(
                                  '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                                ),
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: sheetCtx,
                                    initialDate: selectedDate,
                                    firstDate: DateTime.now().subtract(
                                      const Duration(days: 1),
                                    ),
                                    lastDate: DateTime.now().add(
                                      const Duration(days: 365 * 2),
                                    ),
                                  );
                                  if (picked != null) {
                                    setSheetState(() => selectedDate = picked);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.access_time, size: 16),
                              label: Text(selectedTime.format(ctx)),
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: sheetCtx,
                                  initialTime: selectedTime,
                                );
                                if (picked != null) {
                                  setSheetState(() => selectedTime = picked);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          OutlinedButton(
                            onPressed: () => setSheetState(() => step = 2),
                            child: const Text('Back'),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              onPressed:
                                  (category == 'Medicine' &&
                                      frequency == 'weekly' &&
                                      selectedDays.isEmpty)
                                  ? null
                                  : () {
                                      final title = titleController.text.trim();
                                      if (title.isEmpty) return;
                                      final timeStr = selectedTime.format(ctx);
                                      final dateStr =
                                          '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}';
                                      final isWeeklyMed =
                                          category == 'Medicine' &&
                                          frequency == 'weekly';
                                      final sortedDays = isWeeklyMed
                                          ? normalizeDaysOfWeek(selectedDays)
                                          : const <int>[];
                                      final scheduleText =
                                          category == 'Medicine'
                                          ? '${formatFrequencySummary(frequency, sortedDays)} • $timeStr'
                                          : '$dateStr • $timeStr';
                                      ref
                                          .read(
                                            medicineRemindersProvider.notifier,
                                          )
                                          .addReminder(
                                            name: title,
                                            scheduleLabel: scheduleText,
                                            stageScope: stage,
                                            isSharedWithPartner: true,
                                            partnerOwnerId: forPartner == 'Him'
                                                ? 'secondary_user'
                                                : 'primary_user',
                                            category: category,
                                            forPartner: forPartner,
                                            scheduledAt: combined,
                                            frequency: isWeeklyMed
                                                ? 'weekly'
                                                : 'daily',
                                            daysOfWeek: sortedDays,
                                          );
                                      ref
                                          .read(entryProvider.notifier)
                                          .syncCurrentMotherSnapshot();
                                      Navigator.of(sheetCtx).pop();
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Saved "$title" ($category for $forPartner) & synced.',
                                              ),
                                            ),
                                          );
                                    },
                              child: const Text('Save & Sync'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
