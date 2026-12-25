import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../cycle/cycle_tracker_provider.dart';
import '../onboarding/mode_selection_state.dart';
import '../stage/stage_provider.dart';

class SharedCalendarScreen extends ConsumerStatefulWidget {
  const SharedCalendarScreen({super.key});

  @override
  ConsumerState<SharedCalendarScreen> createState() =>
      _SharedCalendarScreenState();
}

class _SharedCalendarScreenState extends ConsumerState<SharedCalendarScreen> {
  static const _periodColor = Color(0xFFB2244B);
  static const _selectedOutlineColor = Color(0xFF7E1936);
  static const _todayColor = Color(0xFFE7F4F2);
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  late DateTime _displayedMonth;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month);
  }

  void _showMonth(int monthDelta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + monthDelta,
      );
      _selectedDate = null;
    });
  }

  void _selectToday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _displayedMonth = DateTime(today.year, today.month);
      _selectedDate = today;
    });
  }

  @override
  Widget build(BuildContext context) {
    final modeState = ref.watch(modeSelectionProvider);
    final mode = modeState.activeMode(ref.watch(stageProvider));
    final cycle = ref.watch(cycleTrackerProvider);
    final periods = mode == PreNestMode.periodTracker
        ? cycle.loggedPeriods
        : const <LoggedPeriod>[];
    final localizations = MaterialLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstOfMonth = DateTime(
      _displayedMonth.year,
      _displayedMonth.month,
      1,
    );
    final dayCount = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + 1,
      0,
    ).day;
    final firstWeekdayOffset = firstOfMonth.weekday - 1;
    final cellCount = ((firstWeekdayOffset + dayCount + 6) ~/ 7) * 7;

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(
        title: Text(_modeCalendarTitle(mode)),
        backgroundColor: AppTheme.scaffoldBg,
        foregroundColor: AppTheme.textDark,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Today',
            onPressed: _selectToday,
            icon: const Icon(Icons.today_rounded),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: 'Previous month',
                        onPressed: () => _showMonth(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Text(
                        localizations.formatMonthYear(_displayedMonth),
                        style: const TextStyle(
                          color: AppTheme.textDark,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next month',
                        onPressed: () => _showMonth(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: _weekdays
                        .map(
                          (day) => Expanded(
                            child: Center(
                              child: Text(
                                day,
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: cellCount,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          childAspectRatio: 1.15,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                        ),
                    itemBuilder: (context, index) {
                      final day = index - firstWeekdayOffset + 1;
                      if (day < 1 || day > dayCount) {
                        return const SizedBox.shrink();
                      }

                      final date = DateTime(
                        _displayedMonth.year,
                        _displayedMonth.month,
                        day,
                      );
                      final isToday = _sameDay(date, today);
                      final isSelected =
                          _selectedDate != null &&
                          _sameDay(date, _selectedDate!);
                      final isPeriod = periods.any(
                        (period) => period.containsDate(date),
                      );

                      return InkWell(
                        onTap: () => setState(() => _selectedDate = date),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          key: ValueKey(
                            'shared-calendar-day-${date.year}-${date.month}-${date.day}',
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isPeriod
                                ? _periodColor
                                : isToday
                                ? _todayColor
                                : AppTheme.surfaceMuted,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? _selectedOutlineColor
                                  : isToday
                                  ? AppTheme.primaryTeal
                                  : isPeriod
                                  ? _periodColor
                                  : AppTheme.borderLight,
                              width: isSelected ? 2 : 1,
                            ),
                            boxShadow: isSelected
                                ? const [
                                    BoxShadow(
                                      color: _selectedOutlineColor,
                                      spreadRadius: 1.5,
                                      blurRadius: 0,
                                    ),
                                  ]
                                : null,
                          ),
                          child: Text(
                            '$day',
                            style: TextStyle(
                              color: isPeriod
                                  ? Colors.white
                                  : isToday
                                  ? AppTheme.primaryTealDark
                                  : AppTheme.textDark,
                              fontSize: 13,
                              fontWeight: isToday || isSelected || isPeriod
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  if (mode == PreNestMode.periodTracker &&
                      _selectedDate != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      localizations.formatFullDate(_selectedDate!),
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
                        _statusChoice(
                          label: 'Period',
                          selected: periods.any(
                            (period) => period.containsDate(_selectedDate!),
                          ),
                          selectedColor: _periodColor,
                          selectedTextColor: Colors.white,
                          onSelected: () => ref
                              .read(cycleTrackerProvider.notifier)
                              .setPeriodStatus(_selectedDate!, isPeriod: true),
                        ),
                        const SizedBox(width: 10),
                        _statusChoice(
                          label: 'Not period',
                          selected: !periods.any(
                            (period) => period.containsDate(_selectedDate!),
                          ),
                          selectedColor: AppTheme.primaryTealLight,
                          selectedTextColor: AppTheme.primaryTealDark,
                          onSelected: () => ref
                              .read(cycleTrackerProvider.notifier)
                              .setPeriodStatus(_selectedDate!, isPeriod: false),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusChoice({
    required String label,
    required bool selected,
    required Color selectedColor,
    required Color selectedTextColor,
    required VoidCallback onSelected,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: selectedColor,
      labelStyle: TextStyle(
        color: selected ? selectedTextColor : AppTheme.textMuted,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide(color: selected ? selectedColor : AppTheme.borderLight),
      onSelected: (_) => onSelected(),
    );
  }

  String _modeCalendarTitle(PreNestMode mode) {
    return switch (mode) {
      PreNestMode.periodTracker => 'Period calendar',
      PreNestMode.planningPregnancy => 'Planning calendar',
      PreNestMode.pregnant => 'Pregnancy calendar',
      PreNestMode.postpartum => 'Postpartum calendar',
    };
  }

  bool _sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}
