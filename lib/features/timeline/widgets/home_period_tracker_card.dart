import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../cycle/cycle_tracker_provider.dart';
import '../../onboarding/entry_state.dart';
import '../../onboarding/mode_selection_state.dart';

/// Reusable homepage card for Period Tracker and Postpartum modes.
///
/// Renders for both Mother (editable every month) and Father (read-only synced
/// summary with a calm partner support cue). Uses only colors derived from
/// `Theme.of(context).colorScheme`.
class HomePeriodTrackerCard extends ConsumerStatefulWidget {
  const HomePeriodTrackerCard({
    super.key,
    required this.isPostpartum,
    required this.isReadOnly,
  });

  final bool isPostpartum;
  final bool isReadOnly;

  @override
  ConsumerState<HomePeriodTrackerCard> createState() =>
      _HomePeriodTrackerCardState();
}

class _HomePeriodTrackerCardState extends ConsumerState<HomePeriodTrackerCard> {
  bool _showFullMonth = false;
  late DateTime _displayedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month);
  }

  void _syncSnapshot() {
    if (widget.isReadOnly) return;
    ref.read(entryProvider.notifier).syncCurrentMotherSnapshot();
  }

  Future<void> _openEditPeriodSheet({DateTime? focusDate}) async {
    if (widget.isReadOnly) return;
    final initialMonth = focusDate != null
        ? DateTime(focusDate.year, focusDate.month)
        : _displayedMonth;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => PeriodDatesEditorSheet(
        initialMonth: initialMonth,
        initialDate: focusDate,
        onChanged: _syncSnapshot,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final lang = ref.watch(languageProvider);
    final cycle = ref.watch(cycleTrackerProvider);
    final modeState = ref.watch(modeSelectionProvider);
    final irregularMode =
        modeState.irregularCycleMode || cycle.irregularCycleMode;
    final localizations = MaterialLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final hasLoggedPeriods = cycle.loggedPeriods.isNotEmpty;
    final phaseShort = hasLoggedPeriods
        ? _shortPhaseLabel(cycle.currentCyclePhase)
        : 'Not logged';
    final isCurrentlyPeriodDay = cycle.loggedPeriods.any(
      (p) => p.containsDate(today),
    );
    final countdownOrCalmText = widget.isPostpartum
        ? AppStrings.t(
            'Cycle returning? Log whenever it starts — timing varies gently after birth.',
            lang,
          )
        : !hasLoggedPeriods
        ? 'No period dates logged yet — tap Edit Period Dates to start.'
        : irregularMode
        ? AppStrings.t(
            'Flexible range active • No "late" alerts. Cycles vary naturally.',
            lang,
          )
        : _regularRangeText(cycle, today);

    final fatherCue = widget.isPostpartum
        ? 'Support cue: Take a feeding or soothing shift today so she can rest calmly as her body recovers.'
        : _partnerPhaseCue(cycle.currentCyclePhase);

    if (!widget.isPostpartum) {
      final heroHeadline = !hasLoggedPeriods
          ? 'No cycle logged yet'
          : (isCurrentlyPeriodDay
                ? 'Period Day ${cycle.currentCycleDay}'
                : 'Cycle Day ${cycle.currentCycleDay}');

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Calendar toolbar
          Row(
            children: [
              Expanded(
                child: Text(
                  localizations.formatMonthYear(_displayedMonth),
                  style: textTheme.labelLarge?.copyWith(
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_showFullMonth) ...[
                IconButton(
                  tooltip: 'Previous month',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() {
                    _displayedMonth = DateTime(
                      _displayedMonth.year,
                      _displayedMonth.month - 1,
                    );
                  }),
                  icon: const Icon(Icons.chevron_left_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'Next month',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() {
                    _displayedMonth = DateTime(
                      _displayedMonth.year,
                      _displayedMonth.month + 1,
                    );
                  }),
                  icon: const Icon(Icons.chevron_right_rounded, size: 20),
                ),
              ],
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  foregroundColor: AppTheme.floRed,
                ),
                onPressed: () =>
                    setState(() => _showFullMonth = !_showFullMonth),
                icon: Icon(
                  _showFullMonth
                      ? Icons.view_week_rounded
                      : Icons.calendar_month_rounded,
                  size: 16,
                ),
                label: Text(_showFullMonth ? '7-day' : 'Month'),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // 7-day strip on top with circle on today (or expandable month grid)
          if (_showFullMonth)
            _buildMonthGrid(context, cycle, today, localizations)
          else
            _buildHeroWeekStrip(context, cycle, today, localizations),

          const SizedBox(height: 22),

          // Centered hero value + supporting line
          Center(
            child: Column(
              children: [
                if (hasLoggedPeriods) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      widget.isReadOnly
                          ? '$phaseShort • Synced from Her profile'
                          : '$phaseShort • Average cycle: ${cycle.averageCycleLength} days',
                      style: textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.floRed,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ] else if (widget.isReadOnly) ...[
                  Text(
                    'Synced from Her profile',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  heroHeadline,
                  textAlign: TextAlign.center,
                  style: textTheme.headlineMedium?.copyWith(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textDark,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    countdownOrCalmText,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textMuted,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          if (widget.isReadOnly)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.cardBg.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(AppTheme.radiusTile),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.favorite_outline_rounded,
                    size: 16,
                    color: AppTheme.floRed,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      fatherCue,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppTheme.textDark,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Center(
              child: FilledButton.icon(
                onPressed: () => _openEditPeriodSheet(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.floRed,
                  foregroundColor: AppTheme.cardBg,
                ),
                icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                label: Text(AppStrings.t('Edit Period Dates', lang)),
              ),
            ),
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        boxShadow: AppTheme.softShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: AppTheme.tintMint,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.water_drop_rounded,
                    size: 18,
                    color: AppTheme.successGreen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.t('Postpartum Cycle Tracker', lang),
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textDark,
                        ),
                      ),
                      Text(
                        widget.isReadOnly
                            ? 'Synced from Her profile'
                            : 'Gentle return-of-cycle log',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Calm status block (borderless soft surface)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.tintMint.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppTheme.radiusTile),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isCurrentlyPeriodDay
                        ? 'Period logged today'
                        : 'Cycle returning? Log whenever it starts',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    countdownOrCalmText,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppTheme.textMuted,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Calendar toolbar
            Row(
              children: [
                Expanded(
                  child: Text(
                    localizations.formatMonthYear(_displayedMonth),
                    style: textTheme.labelLarge?.copyWith(
                      color: AppTheme.textDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_showFullMonth) ...[
                  IconButton(
                    tooltip: 'Previous month',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() {
                      _displayedMonth = DateTime(
                        _displayedMonth.year,
                        _displayedMonth.month - 1,
                      );
                    }),
                    icon: const Icon(Icons.chevron_left_rounded, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() {
                      _displayedMonth = DateTime(
                        _displayedMonth.year,
                        _displayedMonth.month + 1,
                      );
                    }),
                    icon: const Icon(Icons.chevron_right_rounded, size: 20),
                  ),
                ],
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () =>
                      setState(() => _showFullMonth = !_showFullMonth),
                  icon: Icon(
                    _showFullMonth
                        ? Icons.view_week_rounded
                        : Icons.calendar_month_rounded,
                    size: 16,
                  ),
                  label: Text(_showFullMonth ? '7-day' : 'Month'),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // 7-day strip or mini monthly calendar
            if (_showFullMonth)
              _buildMonthGrid(context, cycle, today, localizations)
            else
              _buildSevenDayStrip(context, cycle, today, localizations),

            const SizedBox(height: 12),

            // Father support cue or Mother edit button
            if (widget.isReadOnly)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(AppTheme.radiusTile),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.favorite_outline_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        fatherCue,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppTheme.textDark,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _openEditPeriodSheet(),
                  icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                  label: Text(AppStrings.t('Edit Period Dates', lang)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroWeekStrip(
    BuildContext context,
    CycleTrackerState cycle,
    DateTime today,
    MaterialLocalizations localizations,
  ) {
    final days = List.generate(
      7,
      (index) => today.subtract(Duration(days: 3 - index)),
    );

    return Row(
      children: days.map((day) {
        final isToday = _isSameDay(day, today);
        final isPeriod = cycle.loggedPeriods.any((p) => p.containsDate(day));
        return Expanded(
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.isReadOnly
                ? null
                : () => _openEditPeriodSheet(focusDate: day),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    localizations.narrowWeekdays[day.weekday % 7],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                      color: isToday ? AppTheme.floRed : AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isPeriod
                          ? AppTheme.floRed
                          : isToday
                          ? AppTheme.cardBg
                          : Colors.transparent,
                      border: isToday && !isPeriod
                          ? Border.all(color: AppTheme.floRed, width: 2)
                          : null,
                      boxShadow: isToday ? AppTheme.softShadow : null,
                    ),
                    child: Text(
                      '${day.day}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: isToday || isPeriod
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: isPeriod
                            ? AppTheme.cardBg
                            : isToday
                            ? AppTheme.floRed
                            : AppTheme.textDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSevenDayStrip(
    BuildContext context,
    CycleTrackerState cycle,
    DateTime today,
    MaterialLocalizations localizations,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final days = List.generate(
      7,
      (index) => today.subtract(Duration(days: 3 - index)),
    );

    return Row(
      children: days.map((day) {
        final isToday = _isSameDay(day, today);
        final isPeriod = cycle.loggedPeriods.any((p) => p.containsDate(day));
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: widget.isReadOnly
                  ? null
                  : () => _openEditPeriodSheet(focusDate: day),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isPeriod
                      ? colorScheme.primary
                      : isToday
                      ? colorScheme.primaryContainer
                      : colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isPeriod
                        ? colorScheme.primary
                        : isToday
                        ? colorScheme.primary
                        : colorScheme.outlineVariant,
                    width: isToday ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      localizations.narrowWeekdays[day.weekday % 7],
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isPeriod
                            ? colorScheme.onPrimary
                            : isToday
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${day.day}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: isPeriod
                            ? colorScheme.onPrimary
                            : isToday
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMonthGrid(
    BuildContext context,
    CycleTrackerState cycle,
    DateTime today,
    MaterialLocalizations localizations,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final firstOfMonth = DateTime(
      _displayedMonth.year,
      _displayedMonth.month,
      1,
    );
    final offset = firstOfMonth.weekday - 1;
    final dayCount = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + 1,
      0,
    ).day;
    final cellCount = ((offset + dayCount + 6) ~/ 7) * 7;

    return Column(
      children: [
        Row(
          children: List.generate(7, (index) {
            return Expanded(
              child: Center(
                child: Text(
                  localizations.narrowWeekdays[(index + 1) % 7],
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cellCount,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 1.25,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
          ),
          itemBuilder: (context, index) {
            final day = index - offset + 1;
            if (day < 1 || day > dayCount) {
              return const SizedBox.shrink();
            }
            final date = DateTime(
              _displayedMonth.year,
              _displayedMonth.month,
              day,
            );
            final isToday = _isSameDay(date, today);
            final isPeriod = cycle.loggedPeriods.any(
              (p) => p.containsDate(date),
            );
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: widget.isReadOnly
                  ? null
                  : () => _openEditPeriodSheet(focusDate: date),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isPeriod
                      ? colorScheme.primary
                      : isToday
                      ? colorScheme.primaryContainer
                      : colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isPeriod || isToday
                        ? colorScheme.primary
                        : colorScheme.outlineVariant,
                    width: isToday ? 1.5 : 1,
                  ),
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isPeriod || isToday
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: isPeriod
                        ? colorScheme.onPrimary
                        : isToday
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurface,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  String _shortPhaseLabel(String rawPhase) => switch (rawPhase) {
    'Menstrual phase' => 'Menstrual',
    'Follicular phase' => 'Follicular',
    'Around ovulation' => 'Ovulation',
    _ => 'Luteal',
  };

  String _regularRangeText(CycleTrackerState cycle, DateTime today) {
    final remaining = cycle.nextPeriodStartDate.difference(today).inDays;
    if (remaining > 0) {
      return 'Estimated next period in ~$remaining days (calm window, variation is normal).';
    }
    return 'Within your estimated cycle window — variations of several days are completely normal.';
  }

  String _partnerPhaseCue(String rawPhase) => switch (rawPhase) {
    'Menstrual phase' => 'Support cue: Offer a warm drink, cozy comfort, or extra help with daily chores today.',
    'Follicular phase' => 'Support cue: Great time for an easy walk together or planning something relaxing for the week.',
    'Around ovulation' => 'Support cue: Check in warmly on how she is feeling and keep hydration and rest routines easy.',
    _ => 'Support cue: Allow extra rest, gentle patience, and comforting meals as energy can dip.',
  };

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Modal bottom sheet allowing the Mother to add, edit, or delete period entries
/// for any past or current month.
class PeriodDatesEditorSheet extends ConsumerStatefulWidget {
  const PeriodDatesEditorSheet({
    super.key,
    required this.initialMonth,
    this.initialDate,
    this.onChanged,
  });

  final DateTime initialMonth;
  final DateTime? initialDate;
  final VoidCallback? onChanged;

  @override
  ConsumerState<PeriodDatesEditorSheet> createState() =>
      _PeriodDatesEditorSheetState();
}

class _PeriodDatesEditorSheetState
    extends ConsumerState<PeriodDatesEditorSheet> {
  late DateTime _month;
  late DateTime _startDate;
  DateTime? _endDate;
  String _flowIntensity = 'Medium';
  String? _editingId;

  @override
  void initState() {
    super.initState();
    _month = DateTime(widget.initialMonth.year, widget.initialMonth.month);
    final now = DateTime.now();
    final seed = widget.initialDate ?? DateTime(now.year, now.month, now.day);
    _startDate = DateTime(seed.year, seed.month, seed.day);
    _endDate = _startDate.add(const Duration(days: 4));
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _editingId = null;
    });
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final firstAllowed = DateTime(now.year - 2, 1, 1);
    final lastAllowed = DateTime(now.year, now.month + 1, 0);
    final clampedStart = _startDate.isBefore(firstAllowed)
        ? firstAllowed
        : (_startDate.isAfter(lastAllowed) ? lastAllowed : _startDate);
    final rawEnd = _endDate ?? clampedStart;
    final clampedEnd = rawEnd.isBefore(clampedStart)
        ? clampedStart
        : (rawEnd.isAfter(lastAllowed) ? lastAllowed : rawEnd);

    final picked = await showDateRangePicker(
      context: context,
      firstDate: firstAllowed,
      lastDate: lastAllowed,
      initialDateRange: DateTimeRange(start: clampedStart, end: clampedEnd),
      helpText: 'Select period start & end dates',
    );
    if (picked == null) return;
    setState(() {
      _startDate = picked.start;
      _endDate = picked.end;
      _month = DateTime(picked.start.year, picked.start.month);
    });
  }

  void _saveEntry() {
    ref
        .read(cycleTrackerProvider.notifier)
        .addOrUpdatePeriodEntry(
          id: _editingId,
          startDate: _startDate,
          endDate: _endDate,
          flowIntensity: _flowIntensity,
        );
    widget.onChanged?.call();
    setState(() => _editingId = null);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Period dates saved & synced.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _loadForEdit(LoggedPeriod entry) {
    setState(() {
      _editingId = entry.id;
      _startDate = entry.startDate;
      _endDate = entry.endDate ?? entry.startDate;
      _flowIntensity = kFlowLevels.contains(entry.flowIntensity)
          ? entry.flowIntensity
          : 'Medium';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localizations = MaterialLocalizations.of(context);
    final cycle = ref.watch(cycleTrackerProvider);
    final monthEntries = cycle.entriesForMonth(_month.year, _month.month);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit Period Dates',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Log, edit, or remove period dates for any past or current month.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 12),

              // Month switcher
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(AppTheme.radiusTile),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: 'Previous month',
                      onPressed: () => _shiftMonth(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Text(
                      localizations.formatMonthYear(_month),
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next month',
                      onPressed: () => _shiftMonth(1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Existing entries in month
              Text(
                'Logged in ${localizations.formatMonthYear(_month)}',
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              if (monthEntries.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceMuted,
                    borderRadius: BorderRadius.circular(AppTheme.radiusTile),
                  ),
                  child: Text(
                    'No period dates logged for this month yet.',
                    style: textTheme.bodySmall,
                  ),
                )
              else
                ...monthEntries.map(
                  (entry) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: _editingId == entry.id
                        ? colorScheme.primaryContainer
                        : colorScheme.surface,
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        Icons.water_drop_rounded,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        '${localizations.formatShortDate(entry.startDate)} – '
                        '${localizations.formatShortDate(entry.endDate ?? entry.startDate)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${entry.durationDays} days • Flow: ${entry.flowIntensity}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit entry',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => _loadForEdit(entry),
                          ),
                          IconButton(
                            tooltip: 'Delete entry',
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: colorScheme.error,
                            ),
                            onPressed: () {
                              ref
                                  .read(cycleTrackerProvider.notifier)
                                  .deletePeriodEntry(entry.id);
                              widget.onChanged?.call();
                              if (_editingId == entry.id) {
                                setState(() => _editingId = null);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 10),

              // Add / Edit form
              Text(
                _editingId == null ? 'Add Period Entry' : 'Update Period Entry',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pickDateRange,
                icon: const Icon(Icons.date_range_rounded, size: 18),
                label: Text(
                  '${localizations.formatShortDate(_startDate)} – '
                  '${localizations.formatShortDate(_endDate ?? _startDate)}',
                ),
              ),
              const SizedBox(height: 10),
              Text('Flow intensity', style: textTheme.labelMedium),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: kFlowLevels.map((level) {
                  final selected = _flowIntensity == level;
                  return ChoiceChip(
                    label: Text(level),
                    selected: selected,
                    onSelected: (_) => setState(() => _flowIntensity = level),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (_editingId != null) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _editingId = null),
                        child: const Text('Cancel Edit'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saveEntry,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(
                        _editingId == null ? 'Save Period' : 'Update',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
