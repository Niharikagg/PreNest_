part of '../timeline_screen.dart';

class _TimelineCalendar extends StatelessWidget {
  static const _periodDayColor = Color(0xFFB2244B);
  static const _selectedDateColor = Color(0xFF7E1936);
  static const _todayColor = Color(0xFFE7F4F2);

  const _TimelineCalendar({
    required this.accent,
    required this.expanded,
    required this.onExpandedChanged,
    required this.displayedMonth,
    required this.selectedDate,
    required this.onMonthChanged,
    required this.onDateSelected,
    this.cycle,
    this.onPeriodStatusChanged,
  });

  final Color accent;
  final CycleTrackerState? cycle;
  final bool expanded;
  final ValueChanged<bool> onExpandedChanged;
  final DateTime displayedMonth;
  final DateTime? selectedDate;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDateSelected;
  final void Function(DateTime date, bool isPeriod)? onPeriodStatusChanged;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstOfMonth = DateTime(displayedMonth.year, displayedMonth.month, 1);
    final offset = firstOfMonth.weekday - 1;
    final dayCount = DateTime(
      displayedMonth.year,
      displayedMonth.month + 1,
      0,
    ).day;
    final cellCount = ((offset + dayCount + 6) ~/ 7) * 7;
    final week = List.generate(
      7,
      (index) => now.subtract(Duration(days: 3 - index)),
    );
    final localizations = MaterialLocalizations.of(context);
    final loggedPeriods = cycle?.loggedPeriods ?? const <LoggedPeriod>[];
    final selectedCalendarDate = selectedDate;
    final periodStatusChanged = onPeriodStatusChanged;
    bool isBleedingDay(DateTime date) =>
        loggedPeriods.any((period) => period.containsDate(date));
    bool isSelectedDay(DateTime date) =>
        selectedDate != null &&
        date.year == selectedDate!.year &&
        date.month == selectedDate!.month &&
        date.day == selectedDate!.day;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.calendar_month_rounded, size: 16, color: accent),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        localizations.formatMonthYear(displayedMonth),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (expanded) ...[
                IconButton(
                  tooltip: 'Previous month',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onMonthChanged(
                    DateTime(displayedMonth.year, displayedMonth.month - 1),
                  ),
                  icon: const Icon(Icons.chevron_left_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'Next month',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onMonthChanged(
                    DateTime(displayedMonth.year, displayedMonth.month + 1),
                  ),
                  icon: const Icon(Icons.chevron_right_rounded, size: 20),
                ),
              ],
              TextButton.icon(
                onPressed: () => onExpandedChanged(!expanded),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                ),
                label: Text(expanded ? 'Collapse' : 'Expand'),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: expanded
                ? Column(
                    children: [
                      Row(
                        children: List.generate(7, (index) {
                          final label =
                              localizations.narrowWeekdays[(index + 1) % 7];
                          return Expanded(
                            child: Center(
                              child: Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppTheme.textMuted,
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
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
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
                            displayedMonth.year,
                            displayedMonth.month,
                            day,
                          );
                          final isToday =
                              date.year == today.year &&
                              date.month == today.month &&
                              date.day == today.day;
                          final selected = isSelectedDay(date);
                          final bleeding = isBleedingDay(date);
                          return InkWell(
                            onTap: () => onDateSelected(date),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              key: ValueKey(
                                'calendar-day-${date.year}-${date.month}-${date.day}',
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: bleeding
                                    ? _periodDayColor
                                    : isToday
                                    ? _todayColor
                                    : AppTheme.surfaceMuted,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selected
                                      ? _selectedDateColor
                                      : isToday
                                      ? accent
                                      : bleeding
                                      ? _periodDayColor
                                      : AppTheme.borderLight,
                                  width: selected ? 2 : 1,
                                ),
                                boxShadow: selected
                                    ? const [
                                        BoxShadow(
                                          color: _selectedDateColor,
                                          spreadRadius: 1.5,
                                          blurRadius: 0,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Text(
                                '$day',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: bleeding
                                      ? Colors.white
                                      : isToday
                                      ? AppTheme.primaryTealDark
                                      : AppTheme.textDark,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  )
                : Row(
                    children: week.map((day) {
                      final today =
                          day.year == now.year &&
                          day.month == now.month &&
                          day.day == now.day;
                      final bleeding = isBleedingDay(day);
                      final selected = isSelectedDay(day);
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: InkWell(
                            onTap: () => onDateSelected(
                              DateTime(day.year, day.month, day.day),
                            ),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              key: ValueKey(
                                'calendar-day-${day.year}-${day.month}-${day.day}',
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              decoration: BoxDecoration(
                                color: bleeding
                                    ? _periodDayColor
                                    : today
                                    ? _todayColor
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selected
                                      ? _selectedDateColor
                                      : today
                                      ? accent
                                      : bleeding
                                      ? _periodDayColor
                                      : AppTheme.borderLight,
                                  width: selected ? 2 : 1,
                                ),
                                boxShadow: selected
                                    ? const [
                                        BoxShadow(
                                          color: _selectedDateColor,
                                          spreadRadius: 1.5,
                                          blurRadius: 0,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    localizations.narrowWeekdays[day.weekday %
                                        7],
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: bleeding
                                          ? Colors.white
                                          : today
                                          ? AppTheme.primaryTealDark
                                          : AppTheme.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${day.day}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: bleeding
                                          ? Colors.white
                                          : today
                                          ? AppTheme.primaryTealDark
                                          : AppTheme.textDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 10),
          if (cycle != null &&
              selectedCalendarDate != null &&
              periodStatusChanged != null) ...[
            Text(
              localizations.formatFullDate(selectedCalendarDate),
              style: const TextStyle(
                color: AppTheme.textDark,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('Period'),
                  selected: isBleedingDay(selectedCalendarDate),
                  selectedColor: _periodDayColor,
                  labelStyle: TextStyle(
                    color: isBleedingDay(selectedCalendarDate)
                        ? Colors.white
                        : _periodDayColor,
                    fontWeight: FontWeight.w700,
                  ),
                  side: BorderSide(
                    color: isBleedingDay(selectedCalendarDate)
                        ? _periodDayColor
                        : AppTheme.borderLight,
                  ),
                  onSelected: (_) =>
                      periodStatusChanged(selectedCalendarDate, true),
                ),
                const SizedBox(width: 10),
                ChoiceChip(
                  label: const Text('Not period'),
                  selected: !isBleedingDay(selectedCalendarDate),
                  selectedColor: AppTheme.primaryTealLight,
                  labelStyle: TextStyle(
                    color: !isBleedingDay(selectedCalendarDate)
                        ? AppTheme.primaryTealDark
                        : AppTheme.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                  side: BorderSide(
                    color: !isBleedingDay(selectedCalendarDate)
                        ? AppTheme.primaryTeal
                        : AppTheme.borderLight,
                  ),
                  onSelected: (_) =>
                      periodStatusChanged(selectedCalendarDate, false),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (cycle case final cycle?)
            _CyclePredictions(cycle: cycle, accent: accent)
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE7A8B6)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 16,
                    color: Color(0xFFFF5C7C),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Checkup today',
                      style: TextStyle(
                        color: Color(0xFF4B0F1E),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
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

class _CyclePredictions extends StatelessWidget {
  const _CyclePredictions({required this.cycle, required this.accent});

  final CycleTrackerState cycle;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final ovulationDay = cycle.estimatedOvulationCycleDay;
    final bleedingDays = cycle.menstrualDurationDays > cycle.averageCycleLength
        ? cycle.averageCycleLength
        : cycle.menstrualDurationDays;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8FA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          Semantics(
            label: 'Cycle phase ring with menstruation overlaid on the follicular phase',
            child: CustomPaint(
              key: const ValueKey('cycle-phase-ring'),
              size: const Size.square(132),
              painter: _CyclePhaseRingPainter(
                cycleLength: cycle.averageCycleLength,
                ovulationDay: ovulationDay,
                bleedingDays: bleedingDays,
                currentDay: cycle.currentCycleDay,
                accent: accent,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 8,
            children: [
              _CycleLegendItem(
                label: 'Menstrual',
                range: 'Days 1–$bleedingDays',
                color: _CyclePhaseRingPainter.menstrualColor,
              ),
              _CycleLegendItem(
                label: 'Follicular',
                range: 'Day 1–${ovulationDay - 1}',
                color: _CyclePhaseRingPainter.follicularColor,
              ),
              _CycleLegendItem(
                label: 'Ovulation',
                range: 'Around day $ovulationDay',
                color: _CyclePhaseRingPainter.ovulationColor,
              ),
              _CycleLegendItem(
                label: 'Luteal',
                range: 'Day ${ovulationDay + 1}–${cycle.averageCycleLength}',
                color: _CyclePhaseRingPainter.lutealColor,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Menstrual days are marked on the follicular arc because follicular starts on day 1. ${cycle.lastPeriodEndDate == null ? 'Bleeding is shown as a 5-day estimate.' : 'Bleeding length uses your last logged dates.'}',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 10,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _CycleDateEstimate(
                label: 'Ovulation',
                date: cycle.estimatedOvulationDate,
                localizations: localizations,
              ),
              _CycleDateEstimate(
                label: 'Next period',
                date: cycle.nextPeriodStartDate,
                localizations: localizations,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CycleLegendItem extends StatelessWidget {
  const _CycleLegendItem({
    required this.label,
    required this.range,
    required this.color,
  });

  final String label;
  final String range;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 136,
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.textDark,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  range,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 10,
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

class _CycleDateEstimate extends StatelessWidget {
  const _CycleDateEstimate({
    required this.label,
    required this.date,
    required this.localizations,
  });

  final String label;
  final DateTime date;
  final MaterialLocalizations localizations;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 10),
          ),
          const SizedBox(height: 3),
          Text(
            localizations.formatShortDate(date),
            style: const TextStyle(
              color: AppTheme.textDark,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CyclePhaseRingPainter extends CustomPainter {
  const _CyclePhaseRingPainter({
    required this.cycleLength,
    required this.ovulationDay,
    required this.bleedingDays,
    required this.currentDay,
    required this.accent,
  });

  static const menstrualColor = Color(0xFFE97991);
  static const follicularColor = Color(0xFF82BFA9);
  static const ovulationColor = Color(0xFFF0BA5D);
  static const lutealColor = Color(0xFF9A8ACB);
  static const _trackColor = Color(0xFFEAE7EA);

  final int cycleLength;
  final int ovulationDay;
  final int bleedingDays;
  final int currentDay;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outerRadius = math.min(size.width, size.height) / 2 - 7;
    const strokeWidth = 12.0;
    final outerRect = Rect.fromCircle(center: center, radius: outerRadius);
    final daySweep = math.pi * 2 / cycleLength;

    final trackPaint = Paint()
      ..color = _trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;
    canvas.drawArc(outerRect, 0, math.pi * 2, false, trackPaint);

    void drawPhase(int startDay, int endDay, Color color) {
      if (startDay > endDay) return;
      final gap = math.min(0.035, daySweep * 0.18);
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt
        ..isAntiAlias = true;
      canvas.drawArc(
        outerRect,
        -math.pi / 2 + (startDay - 1) * daySweep + gap / 2,
        (endDay - startDay + 1) * daySweep - gap,
        false,
        paint,
      );
    }

    final follicularEnd = ovulationDay - 1;
    drawPhase(1, follicularEnd, follicularColor);
    drawPhase(ovulationDay, ovulationDay, ovulationColor);
    drawPhase(ovulationDay + 1, cycleLength, lutealColor);

    final bleedingPaint = Paint()
      ..color = menstrualColor
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    for (var day = 1; day <= bleedingDays; day++) {
      final angle = -math.pi / 2 + (day - 0.5) * daySweep;
      final inner = Offset(
        center.dx + (outerRadius - strokeWidth / 2) * math.cos(angle),
        center.dy + (outerRadius - strokeWidth / 2) * math.sin(angle),
      );
      final outer = Offset(
        center.dx + (outerRadius + strokeWidth / 2) * math.cos(angle),
        center.dy + (outerRadius + strokeWidth / 2) * math.sin(angle),
      );
      canvas.drawLine(inner, outer, bleedingPaint);
    }

    final markerAngle = -math.pi / 2 + (currentDay - 1) * daySweep;
    final markerCenter = Offset(
      center.dx + outerRadius * math.cos(markerAngle),
      center.dy + outerRadius * math.sin(markerAngle),
    );
    canvas.drawCircle(
      markerCenter,
      6,
      Paint()
        ..color = Colors.white
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      markerCenter,
      3.5,
      Paint()
        ..color = accent
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _CyclePhaseRingPainter oldDelegate) {
    return cycleLength != oldDelegate.cycleLength ||
        ovulationDay != oldDelegate.ovulationDay ||
        bleedingDays != oldDelegate.bleedingDays ||
        currentDay != oldDelegate.currentDay ||
        accent != oldDelegate.accent;
  }
}
