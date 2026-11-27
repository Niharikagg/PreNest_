part of '../timeline_screen.dart';

class _TimelineCalendar extends StatefulWidget {
  const _TimelineCalendar({required this.accent});

  final Color accent;

  @override
  State<_TimelineCalendar> createState() => _TimelineCalendarState();
}

class _TimelineCalendarState extends State<_TimelineCalendar> {
  bool _monthExpanded = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final now = DateTime.now();
    final firstOfMonth = DateTime(now.year, now.month, 1);
    final offset = firstOfMonth.weekday - 1;
    final dayCount = DateTime(now.year, now.month + 1, 0).day;
    final cellCount = ((offset + dayCount + 6) ~/ 7) * 7;
    final week = List.generate(
      7,
      (index) => now.subtract(Duration(days: 3 - index)),
    );
    final localizations = MaterialLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => context.push('/calendar'),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_month_rounded,
                        size: 16,
                        color: accent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          localizations.formatMonthYear(now),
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
              ),
              TextButton.icon(
                onPressed: () =>
                    setState(() => _monthExpanded = !_monthExpanded),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: Icon(
                  _monthExpanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                ),
                label: Text(_monthExpanded ? 'Collapse' : 'Expand'),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: _monthExpanded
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
                          final today = day == now.day;
                          return InkWell(
                            onTap: () => context.push('/calendar'),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: today ? accent : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: today ? accent : AppTheme.borderLight,
                                ),
                              ),
                              child: Text(
                                '$day',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: today
                                      ? Colors.white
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
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: InkWell(
                            onTap: () => context.push('/calendar'),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              decoration: BoxDecoration(
                                color: today ? accent : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: today ? accent : AppTheme.borderLight,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    localizations.narrowWeekdays[day.weekday %
                                        7],
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: today
                                          ? Colors.white
                                          : AppTheme.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${day.day}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: today
                                          ? Colors.white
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
          const SizedBox(height: 8),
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
                  color: Color(0xFF6D1D32),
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
