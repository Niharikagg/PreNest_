import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../cycle/cycle_tracker_provider.dart';
import '../../onboarding/entry_state.dart';
import '../../onboarding/mode_selection_state.dart';
import 'home_period_tracker_card.dart';

/// Unified interactive monthly calendar for Planning for Pregnancy mode.
///
/// Displays Period days, Fertile window, and Estimated Ovulation day together
/// on one grid for both Mother (editable) and Father (read-only synced view).
class HomePlanningCalendarCard extends ConsumerStatefulWidget {
  const HomePlanningCalendarCard({super.key, required this.isReadOnly});

  final bool isReadOnly;

  @override
  ConsumerState<HomePlanningCalendarCard> createState() =>
      _HomePlanningCalendarCardState();
}

class _HomePlanningCalendarCardState
    extends ConsumerState<HomePlanningCalendarCard> {
  late DateTime _displayedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
      );
    });
  }

  void _syncSnapshot() {
    if (widget.isReadOnly) return;
    ref.read(entryProvider.notifier).syncCurrentMotherSnapshot();
  }

  Future<void> _openEditor({DateTime? focusDate}) async {
    if (widget.isReadOnly) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => PeriodDatesEditorSheet(
        initialMonth: focusDate != null
            ? DateTime(focusDate.year, focusDate.month)
            : _displayedMonth,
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
    final localizations = MaterialLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final projection = cycle.ovulationAndFertileWindowForMonth(
      _displayedMonth.year,
      _displayedMonth.month,
    );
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

    final irregularMode =
        modeState.irregularCycleMode || cycle.irregularCycleMode;

    // Distinct accessible markers derived strictly from ColorScheme.
    final periodFill = colorScheme.primary;
    final periodFg = colorScheme.onPrimary;
    final fertileFill = colorScheme.tertiaryContainer;
    final fertileBorder = colorScheme.tertiary.withValues(alpha: 0.65);
    final fertileFg = colorScheme.onTertiaryContainer;
    final ovulationRing = colorScheme.onSecondaryContainer;
    final ovulationFill = colorScheme.secondaryContainer;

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
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.event_available_rounded,
                    size: 18,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.t('Period & Ovulation Calendar', lang),
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        widget.isReadOnly
                            ? "Synced from Her profile"
                            : 'Cycle avg: ${projection.estimatedCycleLength} days',
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    irregularMode ? 'Flexible Window' : 'Estimated',
                    style: textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Month navigation
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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
                    localizations.formatMonthYear(_displayedMonth),
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onSurface,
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
            const SizedBox(height: 10),

            // Weekday header
            Row(
              children: List.generate(7, (index) {
                return Expanded(
                  child: Center(
                    child: Text(
                      localizations.narrowWeekdays[(index + 1) % 7],
                      style: textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 6),

            // Calendar grid
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cellCount,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 1.08,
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
                final isPeriod = projection.isPeriodDay(date);
                final isOvulation = projection.isOvulationDay(date);
                final isFertile = projection.isFertileDay(date);

                final Color bg;
                final Color fg;
                final Color borderColor;
                final double borderWidth;

                if (isPeriod) {
                  bg = periodFill;
                  fg = periodFg;
                  borderColor = periodFill;
                  borderWidth = isToday ? 2 : 1;
                } else if (isOvulation) {
                  bg = ovulationFill;
                  fg = ovulationRing;
                  borderColor = ovulationRing;
                  borderWidth = 2.2;
                } else if (isFertile) {
                  bg = fertileFill;
                  fg = fertileFg;
                  borderColor = fertileBorder;
                  borderWidth = isToday ? 1.8 : 1;
                } else {
                  bg = isToday
                      ? colorScheme.primaryContainer.withValues(alpha: 0.4)
                      : colorScheme.surfaceContainerLow;
                  fg = colorScheme.onSurface;
                  borderColor = isToday
                      ? colorScheme.primary
                      : colorScheme.outlineVariant;
                  borderWidth = isToday ? 1.6 : 1;
                }

                return InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: widget.isReadOnly
                      ? null
                      : () => _openEditor(focusDate: date),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: borderColor,
                        width: borderWidth,
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: isPeriod || isOvulation || isToday
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: fg,
                          ),
                        ),
                        if (isOvulation && !isPeriod)
                          Positioned(
                            top: 2,
                            right: 3,
                            child: Icon(
                              Icons.star_rounded,
                              size: 9,
                              color: ovulationRing,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            // Compact legend
            Wrap(
              spacing: 14,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _LegendPill(
                  color: periodFill,
                  borderColor: periodFill,
                  label: 'Period',
                ),
                _LegendPill(
                  color: fertileFill,
                  borderColor: fertileBorder,
                  label: 'Fertile Window',
                ),
                _LegendPill(
                  color: ovulationFill,
                  borderColor: ovulationRing,
                  label: 'Estimated Ovulation',
                  showStar: true,
                  starColor: ovulationRing,
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Informational note (never claim exact certainty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                irregularMode
                    ? 'Informational estimate only: cycles vary naturally, so ovulation and fertile dates are broad estimates, not a certainty.'
                    : 'Informational estimate only: ovulation and fertile days are estimated from your logged cycle dates, not guaranteed.',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ),

            if (!widget.isReadOnly) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                  label: Text(AppStrings.t('Edit Period Dates', lang)),
                ),
              ),
            ] else ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.favorite_outline_rounded,
                    size: 16,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Both partners stay aligned on the same synced fertile window.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _LegendPill extends StatelessWidget {
  const _LegendPill({
    required this.color,
    required this.borderColor,
    required this.label,
    this.showStar = false,
    this.starColor,
  });

  final Color color;
  final Color borderColor;
  final String label;
  final bool showStar;
  final Color? starColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: borderColor, width: showStar ? 1.6 : 1),
          ),
          child: showStar
              ? Icon(Icons.star_rounded, size: 9, color: starColor)
              : null,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}
