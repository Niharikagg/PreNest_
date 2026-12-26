import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../couple/couple_hints_provider.dart';
import '../onboarding/entry_state.dart';
import '../postpartum/postpartum_provider.dart';
import '../pregnancy/anc_planner_provider.dart';
import '../profile/profile_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';
import 'medicine_reminders_provider.dart';
import 'notifications_hub_provider.dart';
import 'reminder.dart';

/// Unified Reminders & Notifications Hub reachable from the top-left bell icon
/// in [AppShell] (`/reminders`).
///
/// Aggregates:
/// - **Medicines & Supplements** ([medicineRemindersProvider])
/// - **Checkups & ANC Visits** ([ancPlannerProvider])
/// - **Vaccinations** (India UIP schedule from [postpartumProvider])
/// - **Other Reminders** (custom/cycle/lab reminders via [otherRemindersProvider])
class NotificationsHubScreen extends ConsumerStatefulWidget {
  const NotificationsHubScreen({super.key});

  @override
  ConsumerState<NotificationsHubScreen> createState() =>
      _NotificationsHubScreenState();
}

class _NotificationsHubScreenState
    extends ConsumerState<NotificationsHubScreen> {
  ReminderCategory _selectedCategory = ReminderCategory.all;
  bool _showOnlyCurrentStageMeds = true;
  bool _didPlayDueChime = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _didPlayDueChime) return;
      final now = DateTime.now();
      final other = ref.read(otherRemindersProvider).asData?.value ?? const [];
      final hasDueOther = other.any((r) => !r.scheduledAt.isAfter(now));
      final hasDueMed = ref
          .read(medicineRemindersProvider)
          .any((r) => !r.takenToday);
      if (hasDueOther || hasDueMed) {
        _didPlayDueChime = true;
        _playAlertChime(showSnack: false);
      }
    });
  }

  void _playAlertChime({bool showSnack = true}) {
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.mediumImpact();
    if (!showSnack || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
        content: Text('Reminder chime played.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final language = ref.watch(languageProvider);
    final couple = ref.watch(coupleProvider);
    final currentStage = ref.watch(stageProvider);
    final activePartner = couple.activePartner;
    final otherPartner = couple.otherPartner;

    final allMedicines = ref.watch(medicineRemindersProvider);
    final ancState = ref.watch(ancPlannerProvider);
    final postpartumState = ref.watch(postpartumProvider);
    final hintsState = ref.watch(coupleHintsProvider);
    final otherRemindersAsync = ref.watch(otherRemindersProvider);
    final otherReminders = otherRemindersAsync.asData?.value ?? const [];

    // Opted-in hints received from the other partner (visible across ALL 4 modes)
    final partnerHints = hintsState.partnerVisibleHints(activePartner.id);
    final unreadPartnerHints = partnerHints
        .where((h) => !h.isAcknowledged)
        .length;
    final hintsSectionTitle = couple.role.isMother
        ? 'Hints from Him'
        : 'Hints from Her';

    // Partner visibility filter for medicines
    final visibleMedicines = allMedicines.where((r) {
      if (r.isSharedWithPartner) return true;
      if (r.partnerOwnerId == 'all') return true;
      return r.partnerOwnerId == activePartner.id;
    }).toList();

    final displayedMedicines = _showOnlyCurrentStageMeds
        ? visibleMedicines
              .where(
                (r) => r.stageScope == null || r.stageScope == currentStage,
              )
              .toList()
        : visibleMedicines;

    final activeName = activePartner.displayName(fallback: couple.role.label);

    final showMeds =
        _selectedCategory == ReminderCategory.all ||
        _selectedCategory == ReminderCategory.medicines;
    final showCheckups =
        _selectedCategory == ReminderCategory.all ||
        _selectedCategory == ReminderCategory.checkups;
    final showVaccines =
        _selectedCategory == ReminderCategory.all ||
        _selectedCategory == ReminderCategory.vaccines;
    final showHints =
        _selectedCategory == ReminderCategory.all ||
        _selectedCategory == ReminderCategory.hints;
    final showOther =
        _selectedCategory == ReminderCategory.all ||
        _selectedCategory == ReminderCategory.other;

    final activeAlerts = <_ActiveAlertItem>[
      ...displayedMedicines
          .where((r) => !r.takenToday)
          .map(
            (r) => _ActiveAlertItem(
              id: r.id,
              title: r.name,
              subtitle:
                  'For ${r.forPartner} • ${r.category} • ${r.displayScheduleLabel}',
              icon: Icons.medication_outlined,
              onSnooze: () {
                ref
                    .read(medicineRemindersProvider.notifier)
                    .snoozeReminder(r.id, minutes: 15);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    behavior: SnackBarBehavior.floating,
                    duration: Duration(seconds: 2),
                    content: Text('Snoozed for 15 minutes.'),
                  ),
                );
              },
              onMarkDone: () => ref
                  .read(medicineRemindersProvider.notifier)
                  .toggleTaken(r.id),
            ),
          ),
      ...otherReminders.map((r) {
        final note = r.note?.trim() ?? '';
        final categoryLabel = note.startsWith('Checkup')
            ? 'Checkup'
            : note.startsWith('Vaccination')
            ? 'Vaccine'
            : 'Other';
        final icon = categoryLabel == 'Checkup'
            ? Icons.event_available_outlined
            : categoryLabel == 'Vaccine'
            ? Icons.vaccines_outlined
            : Icons.notifications_active_outlined;
        final timeStr = TimeOfDay.fromDateTime(r.scheduledAt).format(context);
        return _ActiveAlertItem(
          id: r.id,
          title: r.title,
          subtitle: '$categoryLabel • ${_formatDate(r.scheduledAt)} • $timeStr',
          icon: icon,
          onSnooze: () {
            ref
                .read(otherRemindersProvider.notifier)
                .snoozeReminder(r.id, minutes: 15);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                behavior: SnackBarBehavior.floating,
                duration: Duration(seconds: 2),
                content: Text('Snoozed for 15 minutes.'),
              ),
            );
          },
          onMarkDone: () =>
              ref.read(otherRemindersProvider.notifier).markDone(r.id),
        );
      }),
    ];

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLow,
      appBar: AppBar(
        backgroundColor: colorScheme.surfaceContainerLow,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: colorScheme.surface.withValues(alpha: 0),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reminders & Notifications',
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '$activeName (${couple.role.label}) • ${currentStage.displayName}',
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
            children: [
              // Active / ringing alerts card with chime, Snooze & Mark Done
              // across Medicines, Checkups, Vaccines, and Other in all modes.
              _ActiveAlertsCard(
                pendingAlerts: activeAlerts,
                onTestChime: () => _playAlertChime(),
              ),
              const SizedBox(height: 14),

              // Clinical disclaimer banner
              _ClinicalDisclaimerCard(colorScheme: colorScheme, theme: theme),
              const SizedBox(height: 14),

              // Category filter chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ReminderCategory.values.map((category) {
                    final isSelected = _selectedCategory == category;
                    final count = _countForCategory(
                      category: category,
                      medicines: displayedMedicines,
                      ancState: ancState,
                      postpartumState: postpartumState,
                      unreadPartnerHints: unreadPartnerHints,
                      otherReminders: otherReminders,
                      currentStage: currentStage,
                    );
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        selected: isSelected,
                        showCheckmark: false,
                        shape: const StadiumBorder(),
                        selectedColor: AppTheme.primaryTeal,
                        backgroundColor: AppTheme.cardBg,
                        side: BorderSide(
                          color: isSelected
                              ? AppTheme.primaryTeal
                              : AppTheme.borderLight,
                        ),
                        label: Text(
                          count > 0
                              ? '${AppStrings.t(category.label, language)} ($count)'
                              : AppStrings.t(category.label, language),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: isSelected
                                ? AppTheme.cardBg
                                : AppTheme.textDark,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                        onSelected: (_) {
                          setState(() => _selectedCategory = category);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),

              // 1. Medicines & Supplements
              if (showMeds) ...[
                _SectionHeader(
                  icon: Icons.medication_outlined,
                  title: AppStrings.t('Medicine Reminders', language),
                  trailing: FilterChip(
                    selected: _showOnlyCurrentStageMeds,
                    showCheckmark: false,
                    shape: const StadiumBorder(),
                    selectedColor: AppTheme.tintLilac,
                    backgroundColor: AppTheme.cardBg,
                    side: BorderSide(
                      color: _showOnlyCurrentStageMeds
                          ? AppTheme.primaryTeal.withValues(alpha: 0.35)
                          : AppTheme.borderLight,
                    ),
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      _showOnlyCurrentStageMeds
                          ? 'Current stage'
                          : 'All stages',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: _showOnlyCurrentStageMeds
                            ? AppTheme.primaryTealDark
                            : AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onSelected: (selected) {
                      setState(() => _showOnlyCurrentStageMeds = selected);
                    },
                  ),
                ),
                const SizedBox(height: 8),
                _MedicineAdherenceCard(
                  reminders: displayedMedicines,
                  currentStage: currentStage,
                  showOnlyCurrentStage: _showOnlyCurrentStageMeds,
                  theme: theme,
                  colorScheme: colorScheme,
                ),
                const SizedBox(height: 10),
                if (displayedMedicines.isEmpty)
                  _EmptySectionCard(
                    icon: Icons.medication_outlined,
                    message: 'No medicine reminders for this stage filter.',
                    actionLabel: 'Add Medicine',
                    onAction: () => _showAddMedicineSheet(context),
                  )
                else
                  ...displayedMedicines.map(
                    (reminder) => _MedicineReminderCard(
                      reminder: reminder,
                      otherPartner: otherPartner,
                      onToggleTaken: () => ref
                          .read(medicineRemindersProvider.notifier)
                          .toggleTaken(reminder.id),
                      onSnooze: () {
                        ref
                            .read(medicineRemindersProvider.notifier)
                            .snoozeReminder(reminder.id, minutes: 15);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: Duration(seconds: 2),
                            content: Text('Snoozed for 15 minutes.'),
                          ),
                        );
                      },
                      onChime: () => _playAlertChime(),
                      onToggleShared: () => ref
                          .read(medicineRemindersProvider.notifier)
                          .toggleSharedWithPartner(reminder.id),
                      onDelete: () => ref
                          .read(medicineRemindersProvider.notifier)
                          .deleteReminder(reminder.id),
                    ),
                  ),
                const SizedBox(height: 20),
              ],

              // 2. Checkups & ANC Visits
              if (showCheckups) ...[
                _SectionHeader(
                  icon: Icons.event_available_outlined,
                  title: 'Checkups & ANC Visits',
                  trailing: TextButton.icon(
                    onPressed: () => context.push('/anc-planner'),
                    icon: const Icon(Icons.open_in_new, size: 15),
                    label: Text(AppStrings.t('ANC Planner', language)),
                  ),
                ),
                const SizedBox(height: 8),
                if (currentStage != PregnancyStage.pregnancy &&
                    _selectedCategory == ReminderCategory.all)
                  _StageHintCard(
                    icon: Icons.calendar_today_outlined,
                    title: 'Upcoming visits & checkups',
                    subtitle:
                        'You are currently in ${currentStage.displayName} mode. Open the ANC Planner to review antenatal visit milestones or tap + Add Reminder for a preconception/postnatal checkup.',
                    actionLabel: 'Open ANC Planner',
                    onAction: () => context.push('/anc-planner'),
                  )
                else
                  ...ancState.visits.map(
                    (visit) => _AncVisitCard(
                      visit: visit,
                      onToggle: () => ref
                          .read(ancPlannerProvider.notifier)
                          .toggleVisit(visit.id),
                      onOpenPlanner: () => context.push('/anc-planner'),
                    ),
                  ),
                const SizedBox(height: 20),
              ],

              // 3. Vaccinations (India UIP)
              if (showVaccines) ...[
                _SectionHeader(
                  icon: Icons.vaccines_outlined,
                  title: 'Vaccinations',
                  trailing: TextButton.icon(
                    onPressed: () => context.push('/postpartum'),
                    icon: const Icon(Icons.open_in_new, size: 15),
                    label: Text(AppStrings.t('Postpartum', language)),
                  ),
                ),
                const SizedBox(height: 8),
                if (currentStage != PregnancyStage.postpartum)
                  _StageHintCard(
                    icon: Icons.shield_outlined,
                    title: currentStage == PregnancyStage.pregnancy
                        ? 'Maternal vaccination check'
                        : 'India UIP newborn schedule',
                    subtitle: currentStage == PregnancyStage.pregnancy
                        ? 'Ask your obstetrician about recommended maternal vaccines (such as Td/Tdap and flu shots). Newborn UIP dates appear automatically in Postpartum mode.'
                        : 'Birth, 6, 10, and 14-week newborn immunization reminders appear automatically when Postpartum mode is active.',
                    actionLabel: 'Open Postpartum Tracker',
                    onAction: () => context.push('/postpartum'),
                  )
                else
                  ...kUipVaccineSchedule.map(
                    (group) => _VaccineGroupCard(
                      group: group,
                      postpartumState: postpartumState,
                      onToggleVaccine: (id) => ref
                          .read(postpartumProvider.notifier)
                          .toggleVaccine(id),
                    ),
                  ),
                const SizedBox(height: 20),
              ],

              // 4. Partner Hints (opted-in gentle cues across ALL 4 modes)
              if (showHints) ...[
                _SectionHeader(
                  icon: Icons.volunteer_activism_outlined,
                  title: hintsSectionTitle,
                  trailing: TextButton.icon(
                    onPressed: () => context.push('/couple-quizzes'),
                    icon: const Icon(Icons.quiz_outlined, size: 15),
                    label: const Text('Couple Quiz'),
                  ),
                ),
                const SizedBox(height: 8),
                if (partnerHints.isEmpty)
                  _EmptySectionCard(
                    icon: Icons.volunteer_activism_outlined,
                    message: "No hints from your partner yet — complete today's quiz in Together to share one.",
                    actionLabel: 'Open Couple Quiz',
                    onAction: () => context.push('/couple-quizzes'),
                  )
                else
                  ...partnerHints.map(
                    (hint) => _PartnerHintCard(
                      hint: hint,
                      fallbackSenderLabel: couple.role.isMother ? 'Him' : 'Her',
                      onMarkRead: () {
                        ref
                            .read(coupleHintsProvider.notifier)
                            .acknowledgeHint(hint.id);
                        ref
                            .read(entryProvider.notifier)
                            .syncCurrentMotherSnapshot();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: Duration(seconds: 2),
                            content: Text('Hint marked as read.'),
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 20),
              ],

              // 5. Other Reminders
              if (showOther) ...[
                _SectionHeader(
                  icon: Icons.notifications_none_rounded,
                  title: 'Other Reminders',
                  trailing: TextButton.icon(
                    onPressed: () => _showAddOtherReminderSheet(
                      context,
                      defaultCategoryLabel: 'General / Cycle / Lab',
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add'),
                  ),
                ),
                const SizedBox(height: 8),
                if (otherRemindersAsync.isLoading && otherReminders.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (otherReminders.isEmpty)
                  _EmptySectionCard(
                    icon: Icons.alarm_add_outlined,
                    message:
                        'No custom, cycle, or lab follow-up reminders yet.',
                    actionLabel: 'Add Custom Reminder',
                    onAction: () => _showAddOtherReminderSheet(
                      context,
                      defaultCategoryLabel: 'General / Cycle / Lab',
                    ),
                  )
                else
                  ...otherReminders.map(
                    (reminder) => _OtherReminderCard(
                      reminder: reminder,
                      onChime: () => _playAlertChime(),
                      onSnooze: () {
                        ref
                            .read(otherRemindersProvider.notifier)
                            .snoozeReminder(reminder.id, minutes: 15);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: Duration(seconds: 2),
                            content: Text('Snoozed for 15 minutes.'),
                          ),
                        );
                      },
                      onMarkDone: () => ref
                          .read(otherRemindersProvider.notifier)
                          .markDone(reminder.id),
                      onDelete: () => ref
                          .read(otherRemindersProvider.notifier)
                          .deleteReminder(reminder.id),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('reminders-add-fab'),
        onPressed: () => _showCategoryPickerSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Reminder'),
      ),
    );
  }

  int _countForCategory({
    required ReminderCategory category,
    required List<MedicineReminder> medicines,
    required AncPlannerState ancState,
    required PostpartumState postpartumState,
    required int unreadPartnerHints,
    required List<Reminder> otherReminders,
    required PregnancyStage currentStage,
  }) {
    final pendingMeds = medicines.where((r) => !r.takenToday).length;
    final pendingCheckups = currentStage == PregnancyStage.pregnancy
        ? ancState.visits.where((v) => !v.isCompleted).length
        : 0;
    int pendingVaccines = 0;
    if (currentStage == PregnancyStage.postpartum) {
      for (final group in kUipVaccineSchedule) {
        for (final v in group.vaccines) {
          if (!postpartumState.vaccineRecords.containsKey(v.id)) {
            pendingVaccines++;
          }
        }
      }
    }

    switch (category) {
      case ReminderCategory.all:
        return pendingMeds +
            pendingCheckups +
            pendingVaccines +
            unreadPartnerHints +
            otherReminders.length;
      case ReminderCategory.medicines:
        return pendingMeds;
      case ReminderCategory.checkups:
        return pendingCheckups;
      case ReminderCategory.vaccines:
        return pendingVaccines;
      case ReminderCategory.hints:
        return unreadPartnerHints;
      case ReminderCategory.other:
        return otherReminders.length;
    }
  }

  void _showCategoryPickerSheet(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add Reminder',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose a reminder category to add.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                _PickerOptionTile(
                  icon: Icons.medication_outlined,
                  title: 'Medicine / Supplement',
                  subtitle:
                      'Daily tablet, folic acid, IFA, calcium, or vitamin',
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _showAddMedicineSheet(context);
                  },
                ),
                const SizedBox(height: 8),
                _PickerOptionTile(
                  icon: Icons.event_available_outlined,
                  title: 'Checkup / Appointment',
                  subtitle:
                      'Preconception, ANC visit, scan, or postnatal follow-up',
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _showAddOtherReminderSheet(
                      context,
                      defaultCategoryLabel: 'Checkup',
                      titleHint: 'e.g., Obstetrician visit or TIFFA scan',
                    );
                  },
                ),
                const SizedBox(height: 8),
                _PickerOptionTile(
                  icon: Icons.vaccines_outlined,
                  title: 'Vaccination',
                  subtitle: 'Maternal vaccine or newborn UIP immunization date',
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _showAddOtherReminderSheet(
                      context,
                      defaultCategoryLabel: 'Vaccination',
                      titleHint: 'e.g., 6-week Pentavalent / Tdap booster',
                    );
                  },
                ),
                const SizedBox(height: 8),
                _PickerOptionTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'Other Reminder',
                  subtitle:
                      'Custom, cycle tracking, hydration, or lab follow-up',
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _showAddOtherReminderSheet(
                      context,
                      defaultCategoryLabel: 'Other',
                      titleHint: 'e.g., Repeat Hb blood test',
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAddMedicineSheet(BuildContext context) {
    final nameController = TextEditingController();
    final scheduleController = TextEditingController();
    final notesController = TextEditingController();
    PregnancyStage? selectedStage = ref.read(stageProvider);
    bool isShared = true;
    String frequency = 'daily';
    final Set<int> selectedDays = <int>{};
    final activePartnerId = ref.read(coupleProvider).activePartner.id;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) {
        final theme = Theme.of(bottomSheetContext);
        final colorScheme = theme.colorScheme;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom:
                    MediaQuery.of(bottomSheetContext).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Add Medicine / Supplement',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              Navigator.of(bottomSheetContext).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.tintLilac,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Doctor-advised reminder only. Never self-adjust medications.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.primaryTealDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Medicine / Supplement Name',
                        hintText: 'e.g., Folic acid, IFA, Calcium, Inositol',
                      ),
                    ),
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
                        key: const ValueKey('hub-medicine-frequency-toggle'),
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
                          setModalState(() => frequency = selection.first);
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
                          final isSelected = selectedDays.contains(dayNumber);
                          return FilterChip(
                            key: ValueKey('hub-medicine-day-$dayNumber'),
                            showCheckmark: false,
                            shape: const StadiumBorder(),
                            selected: isSelected,
                            selectedColor: AppTheme.primaryTeal,
                            backgroundColor: AppTheme.cardBg,
                            side: BorderSide(
                              color: isSelected
                                  ? AppTheme.primaryTeal
                                  : AppTheme.borderLight,
                            ),
                            label: Text(
                              kWeekdayChipLetters[index],
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: isSelected
                                    ? AppTheme.cardBg
                                    : AppTheme.textDark,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                            onSelected: (selected) {
                              setModalState(() {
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
                    const SizedBox(height: 12),
                    TextField(
                      controller: scheduleController,
                      decoration: const InputDecoration(
                        labelText: 'Time / Timing',
                        hintText: 'e.g., 8:00 AM or After breakfast',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children:
                          const [
                            'Morning • After breakfast',
                            'Afternoon • Post lunch',
                            'Evening • After dinner',
                            'Night • Before bedtime',
                          ].map((preset) {
                            return ActionChip(
                              label: Text(
                                preset,
                                style: theme.textTheme.labelSmall,
                              ),
                              onPressed: () {
                                setModalState(() {
                                  scheduleController.text = preset;
                                });
                              },
                            );
                          }).toList(),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<PregnancyStage?>(
                      initialValue: selectedStage,
                      decoration: const InputDecoration(
                        labelText: 'Applicable Stage',
                      ),
                      items: [
                        const DropdownMenuItem<PregnancyStage?>(
                          value: null,
                          child: Text('All Journey Stages'),
                        ),
                        ...PregnancyStage.values.map(
                          (s) => DropdownMenuItem<PregnancyStage?>(
                            value: s,
                            child: Text(s.displayName),
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        setModalState(() => selectedStage = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesController,
                      decoration: const InputDecoration(
                        labelText: 'Doctor Advice / Absorption Note',
                        hintText: 'e.g., Take with lemon water, keep 2h gap from calcium',
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Share with partner',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        'Visible on both partner dashboards for supportive adherence',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      value: isShared,
                      activeThumbColor: colorScheme.primary,
                      onChanged: (val) {
                        setModalState(() => isShared = val);
                      },
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed:
                            (frequency == 'weekly' && selectedDays.isEmpty)
                            ? null
                            : () {
                                final name = nameController.text.trim();
                                if (name.isEmpty) return;
                                final sortedDays = frequency == 'weekly'
                                    ? normalizeDaysOfWeek(selectedDays)
                                    : const <int>[];
                                final freqLabel = formatFrequencySummary(
                                  frequency,
                                  sortedDays,
                                );
                                final rawTime = scheduleController.text.trim();
                                final schedule = rawTime.isEmpty
                                    ? '$freqLabel • As advised'
                                    : '$freqLabel • $rawTime';

                                ref
                                    .read(medicineRemindersProvider.notifier)
                                    .addReminder(
                                      name: name,
                                      scheduleLabel: schedule,
                                      stageScope: selectedStage,
                                      isSharedWithPartner: isShared,
                                      notes: notesController.text.trim(),
                                      partnerOwnerId: activePartnerId,
                                      frequency: frequency,
                                      daysOfWeek: sortedDays,
                                    );
                                Navigator.of(bottomSheetContext).pop();
                              },
                        child: const Text('Save Reminder'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAddOtherReminderSheet(
    BuildContext context, {
    required String defaultCategoryLabel,
    String titleHint = 'e.g., Lab follow-up or cycle check',
  }) {
    final titleController = TextEditingController();
    final noteController = TextEditingController();
    DateTime scheduledDate = DateTime.now().add(const Duration(days: 1));
    TimeOfDay scheduledTime = const TimeOfDay(hour: 9, minute: 0);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) {
        final theme = Theme.of(bottomSheetContext);
        final colorScheme = theme.colorScheme;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final combined = DateTime(
              scheduledDate.year,
              scheduledDate.month,
              scheduledDate.day,
              scheduledTime.hour,
              scheduledTime.minute,
            );
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom:
                    MediaQuery.of(bottomSheetContext).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Add $defaultCategoryLabel Reminder',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              Navigator.of(bottomSheetContext).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText: 'Reminder Title',
                        hintText: titleHint,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: Text(_formatDate(scheduledDate)),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: bottomSheetContext,
                                initialDate: scheduledDate,
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365 * 2),
                                ),
                              );
                              if (picked != null) {
                                setModalState(() => scheduledDate = picked);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.access_time, size: 16),
                            label: Text(scheduledTime.format(ctx)),
                            onPressed: () async {
                              final picked = await showTimePicker(
                                context: bottomSheetContext,
                                initialTime: scheduledTime,
                              );
                              if (picked != null) {
                                setModalState(() => scheduledTime = picked);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteController,
                      decoration: const InputDecoration(
                        labelText: 'Notes (Optional)',
                        hintText: 'Clinic name, fasting instructions, etc.',
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () async {
                          final rawTitle = titleController.text.trim();
                          if (rawTitle.isEmpty) return;
                          final noteText = noteController.text.trim();
                          final composedNote =
                              defaultCategoryLabel == 'Other' ||
                                  defaultCategoryLabel ==
                                      'General / Cycle / Lab'
                              ? noteText
                              : noteText.isEmpty
                              ? defaultCategoryLabel
                              : '$defaultCategoryLabel • $noteText';

                          await ref
                              .read(otherRemindersProvider.notifier)
                              .addReminder(
                                title: rawTitle,
                                scheduledAt: combined,
                                note: composedNote,
                              );
                          if (bottomSheetContext.mounted) {
                            Navigator.of(bottomSheetContext).pop();
                          }
                        },
                        child: const Text('Save Reminder'),
                      ),
                    ),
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

class _ActiveAlertItem {
  const _ActiveAlertItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onSnooze,
    required this.onMarkDone,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onSnooze;
  final VoidCallback onMarkDone;
}

class _ActiveAlertsCard extends StatelessWidget {
  const _ActiveAlertsCard({
    required this.pendingAlerts,
    required this.onTestChime,
  });

  final List<_ActiveAlertItem> pendingAlerts;
  final VoidCallback onTestChime;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasPending = pendingAlerts.isNotEmpty;

    return Card(
      key: const ValueKey('reminders-active-alerts-card'),
      color: hasPending ? colorScheme.primaryContainer : colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: hasPending ? colorScheme.primary : colorScheme.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  hasPending
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_none_rounded,
                  size: 20,
                  color: hasPending
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hasPending
                        ? 'Active Alerts (${pendingAlerts.length})'
                        : 'No Active Alerts Right Now',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: hasPending
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('reminders-test-chime-button'),
                  onPressed: onTestChime,
                  icon: const Icon(Icons.volume_up_outlined, size: 16),
                  label: const Text('Test Chime'),
                ),
              ],
            ),
            if (hasPending) ...[
              const SizedBox(height: 8),
              ...pendingAlerts.take(4).map((alert) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            alert.icon,
                            size: 16,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              alert.title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        alert.subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: alert.onSnooze,
                            icon: const Icon(Icons.snooze_rounded, size: 16),
                            label: const Text('Snooze 15m'),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: alert.onMarkDone,
                            icon: const Icon(Icons.check_rounded, size: 16),
                            label: const Text('Mark Done'),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class _ClinicalDisclaimerCard extends StatelessWidget {
  const _ClinicalDisclaimerCard({
    required this.colorScheme,
    required this.theme,
  });

  final ColorScheme colorScheme;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: AppTheme.tintLilac,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: BorderSide(color: AppTheme.primaryTeal.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.verified_outlined,
              color: AppTheme.primaryTeal,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Doctor-Advised Schedule Companion',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: AppTheme.primaryTealDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Reminders help you stay on schedule with what your doctor has advised—never self-adjust doses or skip recommended visits without consulting your clinician.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.primaryTealDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _MedicineAdherenceCard extends StatelessWidget {
  const _MedicineAdherenceCard({
    required this.reminders,
    required this.currentStage,
    required this.showOnlyCurrentStage,
    required this.theme,
    required this.colorScheme,
  });

  final List<MedicineReminder> reminders;
  final PregnancyStage currentStage;
  final bool showOnlyCurrentStage;
  final ThemeData theme;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final takenCount = reminders.where((r) => r.takenToday).length;
    final totalCount = reminders.length;
    final progress = totalCount > 0 ? takenCount / totalCount : 0.0;
    final allDone = totalCount > 0 && takenCount == totalCount;

    return Card(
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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Today's Schedule Adherence",
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      showOnlyCurrentStage
                          ? '${currentStage.displayName} focus'
                          : 'All journey stages',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: allDone
                        ? colorScheme.primaryContainer
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$takenCount / $totalCount Taken',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: allDone
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedicineReminderCard extends StatelessWidget {
  const _MedicineReminderCard({
    required this.reminder,
    required this.otherPartner,
    required this.onToggleTaken,
    required this.onSnooze,
    required this.onChime,
    required this.onToggleShared,
    required this.onDelete,
  });

  final MedicineReminder reminder;
  final PartnerProfile otherPartner;
  final VoidCallback onToggleTaken;
  final VoidCallback onSnooze;
  final VoidCallback onChime;
  final VoidCallback onToggleShared;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDone = reminder.takenToday;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: isDone ? colorScheme.surfaceContainerLow : colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDone ? colorScheme.primary : colorScheme.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    style: IconButton.styleFrom(
                      shape: const CircleBorder(),
                      backgroundColor: isDone
                          ? AppTheme.tintLilac
                          : AppTheme.surfaceMuted,
                    ),
                    onPressed: onToggleTaken,
                    icon: Icon(
                      isDone
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: isDone
                          ? AppTheme.primaryTeal
                          : AppTheme.textMuted,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              reminder.name,
                              style: theme.textTheme.titleSmall?.copyWith(
                                decoration: isDone
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: isDone
                                    ? colorScheme.onSurfaceVariant
                                    : colorScheme.onSurface,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              reminder.stageScope?.displayName ?? 'All Modes',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.access_time_rounded,
                            size: 14,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            reminder.displayScheduleLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (reminder.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  reminder.notes,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Divider(height: 1, color: colorScheme.outlineVariant),
            const SizedBox(height: 4),
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onToggleShared,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          reminder.isSharedWithPartner
                              ? Icons.favorite_rounded
                              : Icons.lock_outline_rounded,
                          size: 14,
                          color: reminder.isSharedWithPartner
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          reminder.isSharedWithPartner
                              ? 'Shared with ${otherPartner.displayName()}'
                              : 'Private to you',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: reminder.isSharedWithPartner
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                if (!isDone) ...[
                  IconButton(
                    tooltip: 'Play reminder chime',
                    icon: Icon(
                      Icons.volume_up_outlined,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    onPressed: onChime,
                  ),
                  IconButton(
                    tooltip: 'Snooze 15 minutes',
                    icon: Icon(
                      Icons.snooze_rounded,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    onPressed: onSnooze,
                  ),
                ],
                IconButton(
                  tooltip: 'Delete reminder',
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onPressed: onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AncVisitCard extends StatelessWidget {
  const _AncVisitCard({
    required this.visit,
    required this.onToggle,
    required this.onOpenPlanner,
  });

  final AncVisit visit;
  final VoidCallback onToggle;
  final VoidCallback onOpenPlanner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final done = visit.isCompleted;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: done ? colorScheme.surfaceContainerLow : colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: done ? colorScheme.primary : colorScheme.outlineVariant,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        leading: SizedBox(
          width: 48,
          height: 48,
          child: IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(
              minWidth: 48,
              minHeight: 48,
            ),
            style: IconButton.styleFrom(
              shape: const CircleBorder(),
              backgroundColor: done
                  ? AppTheme.tintLilac
                  : AppTheme.surfaceMuted,
            ),
            onPressed: onToggle,
            icon: Icon(
              done
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: done ? AppTheme.primaryTeal : AppTheme.textMuted,
              size: 26,
            ),
          ),
        ),
        title: Text(
          visit.title,
          style: theme.textTheme.titleSmall?.copyWith(
            decoration: done ? TextDecoration.lineThrough : null,
            color: done ? colorScheme.onSurfaceVariant : colorScheme.onSurface,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${visit.weekRange} • Trimester ${visit.trimester}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        trailing: IconButton(
          tooltip: 'Open ANC Planner',
          icon: Icon(
            Icons.chevron_right_rounded,
            color: colorScheme.onSurfaceVariant,
          ),
          onPressed: onOpenPlanner,
        ),
      ),
    );
  }
}

class _VaccineGroupCard extends StatelessWidget {
  const _VaccineGroupCard({
    required this.group,
    required this.postpartumState,
    required this.onToggleVaccine,
  });

  final VaccineGroup group;
  final PostpartumState postpartumState;
  final ValueChanged<String> onToggleVaccine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dueLabel = _computeDueLabel(
      group.ageGroup,
      postpartumState.deliveryDate,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  group.ageGroup,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (dueLabel != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      dueLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            ...group.vaccines.map((vaccine) {
              final isDone = postpartumState.vaccineRecords.containsKey(
                vaccine.id,
              );
              return CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: colorScheme.primary,
                value: isDone,
                title: Text(
                  vaccine.name,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    decoration: isDone ? TextDecoration.lineThrough : null,
                    color: isDone
                        ? colorScheme.onSurfaceVariant
                        : colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  vaccine.details,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                onChanged: (_) => onToggleVaccine(vaccine.id),
              );
            }),
          ],
        ),
      ),
    );
  }

  String? _computeDueLabel(String ageGroup, DateTime? deliveryDate) {
    if (deliveryDate == null) return null;
    final offsetDays = switch (ageGroup) {
      'At Birth' => 0,
      '6 Weeks' => 42,
      '10 Weeks' => 70,
      '14 Weeks' => 98,
      _ => null,
    };
    if (offsetDays == null) return null;
    final dueDate = deliveryDate.add(Duration(days: offsetDays));
    return 'Due ${_formatDate(dueDate)}';
  }
}

class _OtherReminderCard extends StatelessWidget {
  const _OtherReminderCard({
    required this.reminder,
    required this.onChime,
    required this.onSnooze,
    required this.onMarkDone,
    required this.onDelete,
  });

  final Reminder reminder;
  final VoidCallback onChime;
  final VoidCallback onSnooze;
  final VoidCallback onMarkDone;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final timeStr = TimeOfDay.fromDateTime(reminder.scheduledAt)
        .format(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.notifications_active_outlined,
                    size: 20,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reminder.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_formatDate(reminder.scheduledAt)} • $timeStr',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (reminder.note != null &&
                          reminder.note!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          reminder.note!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Play reminder chime',
                  icon: Icon(
                    Icons.volume_up_outlined,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  onPressed: onChime,
                ),
                IconButton(
                  tooltip: 'Delete reminder',
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onPressed: onDelete,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: onSnooze,
                  icon: const Icon(Icons.snooze_rounded, size: 16),
                  label: const Text('Snooze 15m'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: onMarkDone,
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text('Mark Done'),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StageHintCard extends StatelessWidget {
  const _StageHintCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Card(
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
                Icon(icon, size: 18, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptySectionCard extends StatelessWidget {
  const _EmptySectionCard({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Card(
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(icon, size: 28, color: colorScheme.onSurfaceVariant),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add, size: 16),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerOptionTile extends StatelessWidget {
  const _PickerOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Card(
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: colorScheme.onPrimaryContainer),
        ),
        title: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: colorScheme.onSurface,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: colorScheme.onSurfaceVariant,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _PartnerHintCard extends StatelessWidget {
  const _PartnerHintCard({
    required this.hint,
    required this.fallbackSenderLabel,
    required this.onMarkRead,
  });

  final SmartPartnerHint hint;
  final String fallbackSenderLabel;
  final VoidCallback onMarkRead;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isUnread = !hint.isAcknowledged;
    final senderName = hint.fromPartnerName.trim().isEmpty
        ? fallbackSenderLabel
        : hint.fromPartnerName.trim();
    final timeStr = TimeOfDay.fromDateTime(hint.createdAt).format(context);

    return Card(
      key: ValueKey('partner-hint-card-${hint.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      color: isUnread ? colorScheme.primaryContainer : colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isUnread ? colorScheme.primary : colorScheme.outlineVariant,
          width: isUnread ? 1.2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isUnread
                      ? Icons.auto_awesome_rounded
                      : Icons.favorite_outline_rounded,
                  size: 18,
                  color: isUnread
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Hint from $senderName',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: isUnread
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isUnread
                        ? colorScheme.primary
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isUnread ? 'New' : 'Read',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isUnread
                          ? colorScheme.onPrimary
                          : colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              hint.hintText,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isUnread
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurface,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 13,
                  color: isUnread
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${_formatDate(hint.createdAt)} • $timeStr • Opted-in cue',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isUnread
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (isUnread)
                  FilledButton.tonalIcon(
                    key: ValueKey('partner-hint-mark-read-${hint.id}'),
                    onPressed: onMarkRead,
                    icon: const Icon(Icons.done_rounded, size: 16),
                    label: const Text('Mark Read'),
                    style: FilledButton.styleFrom(
                      backgroundColor: colorScheme.surface,
                      foregroundColor: colorScheme.onSurface,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
