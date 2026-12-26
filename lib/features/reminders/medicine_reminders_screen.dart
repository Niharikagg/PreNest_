import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../profile/profile_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';
import 'medicine_reminders_provider.dart';

class MedicineRemindersScreen extends ConsumerStatefulWidget {
  const MedicineRemindersScreen({super.key});

  @override
  ConsumerState<MedicineRemindersScreen> createState() =>
      _MedicineRemindersScreenState();
}

class _MedicineRemindersScreenState
    extends ConsumerState<MedicineRemindersScreen> {
  // Filter: null means show all stages, otherwise filter by specific PregnancyStage
  PregnancyStage? _filterStage;
  bool _showOnlyCurrentStage = true;

  @override
  Widget build(BuildContext context) {
    final couple = ref.watch(coupleProvider);
    final currentStage = ref.watch(stageProvider);
    final allReminders = ref.watch(medicineRemindersProvider);
    final activePartner = couple.activePartner;
    final otherPartner = couple.otherPartner;
    final theme = Theme.of(context);

    // Apply partner data sharing filter:
    // Shared reminders (isSharedWithPartner == true) are visible to both.
    // Private reminders are only visible to the owner.
    final partnerVisibleReminders = allReminders.where((r) {
      if (r.isSharedWithPartner) return true;
      if (r.partnerOwnerId == 'all') return true;
      return r.partnerOwnerId == activePartner.id;
    }).toList();

    // Stage filter:
    final effectiveStage = _showOnlyCurrentStage
        ? (_filterStage ?? currentStage)
        : _filterStage;

    final displayedReminders = partnerVisibleReminders.where((r) {
      if (effectiveStage == null) return true;
      // Reminders with stageScope == null apply to all stages
      return r.stageScope == null || r.stageScope == effectiveStage;
    }).toList();

    final takenCount = displayedReminders.where((r) => r.takenToday).length;
    final totalCount = displayedReminders.length;
    final progress = totalCount > 0 ? (takenCount / totalCount) : 0.0;

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppTheme.scaffoldBg,
        elevation: 0,
        foregroundColor: AppTheme.textDark,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Medicine & Supplement Reminders',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              '${activePartner.displayName(fallback: couple.role.label)} (${couple.role.label}) • ${currentStage.displayName}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
            children: [
              // Mandatory gentle clinical advisory banner
              Card(
                elevation: 0,
                color: AppTheme.tintLilac,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  side: BorderSide(
                    color: AppTheme.primaryTeal.withValues(alpha: 0.2),
                    width: 1.2,
                  ),
                ),
                child: const Padding(
                  padding: EdgeInsets.all(14.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        color: AppTheme.primaryTeal,
                        size: 22,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Doctor-Advised Schedule Companion',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                                color: AppTheme.primaryTealDark,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Reminders help you stay on schedule with what your doctor has advised—never self-adjust doses without consulting your doctor.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: AppTheme.primaryTealDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Adherence Summary Card
              Card(
                elevation: 0,
                color: AppTheme.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  side: const BorderSide(
                    color: AppTheme.borderLight,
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
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppTheme.tintLilac,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.medication_rounded,
                                  size: 20,
                                  color: AppTheme.primaryTeal,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Today's Schedule Adherence",
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    _showOnlyCurrentStage
                                        ? '${currentStage.displayName} stage focus'
                                        : 'All registered stages',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: takenCount == totalCount && totalCount > 0
                                  ? AppTheme.successGreenLight
                                  : AppTheme.surfaceMuted,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$takenCount / $totalCount Taken',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color:
                                    takenCount == totalCount && totalCount > 0
                                    ? AppTheme.successGreen
                                    : AppTheme.primaryTeal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: AppTheme.surfaceMuted,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            progress == 1.0
                                ? AppTheme.successGreen
                                : AppTheme.primaryTeal,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            Icons.people_alt_outlined,
                            size: 14,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Shared reminders are visible on both ${couple.coupleName} dashboards.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      showCheckmark: false,
                      shape: const StadiumBorder(),
                      selected: _showOnlyCurrentStage,
                      selectedColor: AppTheme.primaryTeal,
                      backgroundColor: AppTheme.cardBg,
                      side: BorderSide(
                        color: _showOnlyCurrentStage
                            ? AppTheme.primaryTeal
                            : AppTheme.borderLight,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _showOnlyCurrentStage
                            ? AppTheme.cardBg
                            : AppTheme.textDark,
                      ),
                      label: Text(
                        'Current Stage (${currentStage.displayName})',
                      ),
                      onSelected: (selected) {
                        setState(() {
                          _showOnlyCurrentStage = selected;
                          if (selected) {
                            _filterStage = currentStage;
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      showCheckmark: false,
                      shape: const StadiumBorder(),
                      selected: !_showOnlyCurrentStage && _filterStage == null,
                      selectedColor: AppTheme.primaryTeal,
                      backgroundColor: AppTheme.cardBg,
                      side: BorderSide(
                        color: !_showOnlyCurrentStage && _filterStage == null
                            ? AppTheme.primaryTeal
                            : AppTheme.borderLight,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: !_showOnlyCurrentStage && _filterStage == null
                            ? AppTheme.cardBg
                            : AppTheme.textDark,
                      ),
                      label: const Text('All Stages'),
                      onSelected: (selected) {
                        setState(() {
                          _showOnlyCurrentStage = false;
                          _filterStage = null;
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    ...PregnancyStage.values.map((stage) {
                      final isSelected =
                          !_showOnlyCurrentStage && _filterStage == stage;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: FilterChip(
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
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? AppTheme.cardBg
                                : AppTheme.textDark,
                          ),
                          label: Text(stage.displayName),
                          onSelected: (selected) {
                            setState(() {
                              _showOnlyCurrentStage = false;
                              _filterStage = selected ? stage : null;
                            });
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Reminders list
              if (displayedReminders.isEmpty)
                Card(
                  elevation: 0,
                  color: AppTheme.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    side: const BorderSide(color: AppTheme.borderLight),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(32.0),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.medication_outlined,
                            size: 36,
                            color: AppTheme.textMuted,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'No reminders for this filter.',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                ...displayedReminders.map((reminder) {
                  return _buildReminderCard(
                    context,
                    reminder,
                    theme,
                    otherPartner,
                  );
                }),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddReminderBottomSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Reminder'),
      ),
    );
  }

  Widget _buildReminderCard(
    BuildContext context,
    MedicineReminder reminder,
    ThemeData theme,
    PartnerProfile otherPartner,
  ) {
    final isDone = reminder.takenToday;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: isDone ? AppTheme.surfaceMuted : AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: BorderSide(
          color: isDone
              ? AppTheme.primaryTeal.withValues(alpha: 0.3)
              : AppTheme.borderLight,
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Taken toggle checkbox button (48x48 round target)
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
                    onPressed: () {
                      ref
                          .read(medicineRemindersProvider.notifier)
                          .toggleTaken(reminder.id);
                    },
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
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              reminder.name,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                decoration: isDone
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: isDone
                                    ? AppTheme.textMuted
                                    : AppTheme.textDark,
                              ),
                            ),
                          ),
                          // Stage pill
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: reminder.stageScope != null
                                  ? AppTheme.tintSky
                                  : AppTheme.surfaceMuted,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              reminder.stageScope?.displayName ?? 'All Modes',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: reminder.stageScope != null
                                    ? AppTheme.primaryTealDark
                                    : AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            size: 14,
                            color: AppTheme.primaryTeal,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            reminder.displayScheduleLabel,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryTeal,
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
                  color: AppTheme.tintLilac,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.primaryTeal.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: AppTheme.primaryTeal,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        reminder.notes,
                        style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: AppTheme.primaryTealDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            const Divider(height: 1, color: AppTheme.borderLight),
            const SizedBox(height: 6),
            Row(
              children: [
                // Partner sharing indicator & toggle
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    ref
                        .read(medicineRemindersProvider.notifier)
                        .toggleSharedWithPartner(reminder.id);
                  },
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
                              ? AppTheme.warmRose
                              : AppTheme.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          reminder.isSharedWithPartner
                              ? 'Shared with ${otherPartner.displayName()}'
                              : 'Private to you',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: reminder.isSharedWithPartner
                                ? AppTheme.warmRoseDark
                                : AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                // Delete button
                IconButton(
                  tooltip: 'Delete reminder',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  color: AppTheme.textMuted,
                  onPressed: () {
                    ref
                        .read(medicineRemindersProvider.notifier)
                        .deleteReminder(reminder.id);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAddReminderBottomSheet(BuildContext context) {
    final nameController = TextEditingController();
    final scheduleController = TextEditingController();
    final notesController = TextEditingController();
    PregnancyStage? selectedStage = ref.read(stageProvider);
    bool isShared = true;
    String frequency = 'daily';
    final Set<int> selectedDays = <int>{};
    final activePartnerId = ref.read(coupleProvider).activePartner.id;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bottomSheetContext) {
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
                        const Text(
                          'Add Medicine / Supplement',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textDark,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              Navigator.of(bottomSheetContext).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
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
                      child: const Text(
                        'Doctor-advised reminder only. Never self-adjust medications.',
                        style: TextStyle(
                          fontSize: 12,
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
                      style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                        color: Theme.of(ctx).colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        key: const ValueKey(
                          'med-screen-medicine-frequency-toggle',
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
                            key: ValueKey('med-screen-medicine-day-$dayNumber'),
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
                              style: Theme.of(ctx).textTheme.labelMedium
                                  ?.copyWith(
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
                          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                            color: Theme.of(ctx).colorScheme.error,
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
                    // Quick schedule chips
                    Wrap(
                      spacing: 8,
                      children:
                          [
                            'Morning • After breakfast',
                            'Afternoon • Post lunch',
                            'Evening • After dinner',
                            'Night • Before bedtime',
                          ].map((preset) {
                            return ActionChip(
                              label: Text(
                                preset,
                                style: const TextStyle(fontSize: 11),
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
                        setModalState(() {
                          selectedStage = val;
                        });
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
                      title: const Text(
                        'Share with partner',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Displays on both partner dashboards for supportive adherence',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      value: isShared,
                      activeThumbColor: AppTheme.primaryTeal,
                      onChanged: (val) {
                        setModalState(() {
                          isShared = val;
                        });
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
                                if (nameController.text.trim().isEmpty) return;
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
                                      name: nameController.text.trim(),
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
}
