import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Available symptom tracking tags for Cycle & PCOD/PCOS.
const List<String> kAvailablePcosSymptoms = [
  'Cramps',
  'Bloating',
  'Fatigue',
  'Acne',
  'Mood shifts',
  'Pelvic discomfort',
  'Hair thinning',
];

/// Flow intensity levels.
const List<String> kFlowLevels = ['Spotting', 'Light', 'Medium', 'Heavy'];

class LoggedPeriod {
  const LoggedPeriod({
    required this.startDate,
    this.endDate,
    this.excludedDates = const {},
  });

  final DateTime startDate;
  final DateTime? endDate;
  final Set<DateTime> excludedDates;

  bool coversDate(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = endDate == null
        ? start
        : DateTime(endDate!.year, endDate!.month, endDate!.day);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  bool containsDate(DateTime date) =>
      coversDate(date) &&
      !excludedDates.any((excluded) => _dateOnly(excluded) == _dateOnly(date));
}

class CycleTrackerState {
  final DateTime lastPeriodStartDate;
  final DateTime? lastPeriodEndDate;
  final int usualCycleLength;
  final List<LoggedPeriod>? periodHistory;
  final bool irregularCycleMode;
  final Set<String> selectedSymptoms;
  final String flowIntensity;
  final String hormoneNotes;

  const CycleTrackerState({
    required this.lastPeriodStartDate,
    this.lastPeriodEndDate,
    int averageCycleLength = 28,
    this.periodHistory,
    this.irregularCycleMode = true,
    required this.selectedSymptoms,
    this.flowIntensity = 'Not logged',
    this.hormoneNotes = '',
  }) : usualCycleLength = averageCycleLength;

  List<LoggedPeriod> get loggedPeriods {
    final periods = periodHistory == null
        ? [
            LoggedPeriod(
              startDate: lastPeriodStartDate,
              endDate: lastPeriodEndDate,
            ),
          ]
        : List<LoggedPeriod>.of(periodHistory!);
    periods.sort((a, b) => b.startDate.compareTo(a.startDate));
    return periods;
  }

  int get averageCycleLength {
    final starts =
        loggedPeriods
            .map(
              (period) => DateTime(
                period.startDate.year,
                period.startDate.month,
                period.startDate.day,
              ),
            )
            .toList()
          ..sort();
    if (starts.length < 2) return usualCycleLength;

    var totalDays = 0;
    var intervalCount = 0;
    for (var index = 1; index < starts.length; index++) {
      final interval = starts[index].difference(starts[index - 1]).inDays;
      if (interval > 0) {
        totalDays += interval;
        intervalCount++;
      }
    }
    return intervalCount == 0
        ? usualCycleLength
        : (totalDays / intervalCount).round();
  }

  /// Days elapsed since the start of the last logged period.
  int get daysSinceLastPeriod {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(
      lastPeriodStartDate.year,
      lastPeriodStartDate.month,
      lastPeriodStartDate.day,
    );
    final difference = today.difference(start).inDays;
    return difference >= 0 ? difference : 0;
  }

  int get currentCycleDay => daysSinceLastPeriod % averageCycleLength + 1;

  DateTime get currentCycleStartDate {
    final elapsedCycles = daysSinceLastPeriod ~/ averageCycleLength;
    return DateTime(
      lastPeriodStartDate.year,
      lastPeriodStartDate.month,
      lastPeriodStartDate.day,
    ).add(Duration(days: elapsedCycles * averageCycleLength));
  }

  DateTime get nextPeriodStartDate =>
      currentCycleStartDate.add(Duration(days: averageCycleLength));

  int get menstrualDurationDays {
    final durations = loggedPeriods
        .map((period) {
          final start = _dateOnly(period.startDate);
          final end = _dateOnly(period.endDate ?? period.startDate);
          final excluded = period.excludedDates.where((date) {
            final day = _dateOnly(date);
            return !day.isBefore(start) && !day.isAfter(end);
          }).length;
          return end.difference(start).inDays + 1 - excluded;
        })
        .where((duration) => duration > 0)
        .toList();
    if (durations.isEmpty) return 5;
    return (durations.reduce((sum, duration) => sum + duration) /
            durations.length)
        .round();
  }

  int get estimatedOvulationCycleDay {
    final estimatedDay = averageCycleLength - 14;
    return estimatedDay < 1 ? 1 : estimatedDay;
  }

  DateTime get estimatedOvulationDate =>
      currentCycleStartDate.add(Duration(days: estimatedOvulationCycleDay - 1));

  DateTime get estimatedLutealStartDate =>
      currentCycleStartDate.add(Duration(days: estimatedOvulationCycleDay));

  String get currentCyclePhase {
    final bleedingDays = menstrualDurationDays > averageCycleLength
        ? averageCycleLength
        : menstrualDurationDays;
    if (currentCycleDay <= bleedingDays) {
      return 'Menstrual phase';
    }
    if (currentCycleDay < estimatedOvulationCycleDay) {
      return 'Follicular phase';
    }
    if (currentCycleDay == estimatedOvulationCycleDay) {
      return 'Around ovulation';
    }
    return 'Luteal phase';
  }

  /// Friendly clinical reassurance message tailored to irregular vs regular tracking.
  String get cycleReassuranceMessage {
    if (irregularCycleMode) {
      return 'Flexible cycle window active. With PCOD/PCOS, cycle lengths vary naturally (often 32–45+ days). '
          'PreNest tracks your symptoms and patterns without stressful countdowns or "late" alerts.';
    }
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final remainingDays = nextPeriodStartDate.difference(todayDate).inDays;
    if (remainingDays > 0) {
      return 'Approx. $remainingDays days until next expected cycle window based on your $averageCycleLength-day average.';
    } else {
      return 'Within your estimated cycle window. Note: variations of several days are completely normal.';
    }
  }

  CycleTrackerState copyWith({
    DateTime? lastPeriodStartDate,
    DateTime? lastPeriodEndDate,
    bool clearLastPeriodEndDate = false,
    int? averageCycleLength,
    List<LoggedPeriod>? periodHistory,
    bool clearPeriodHistory = false,
    bool? irregularCycleMode,
    Set<String>? selectedSymptoms,
    String? flowIntensity,
    String? hormoneNotes,
  }) {
    return CycleTrackerState(
      lastPeriodStartDate: lastPeriodStartDate ?? this.lastPeriodStartDate,
      lastPeriodEndDate: clearLastPeriodEndDate
          ? null
          : lastPeriodEndDate ?? this.lastPeriodEndDate,
      averageCycleLength: averageCycleLength ?? usualCycleLength,
      periodHistory: clearPeriodHistory
          ? const []
          : periodHistory ?? this.periodHistory,
      irregularCycleMode: irregularCycleMode ?? this.irregularCycleMode,
      selectedSymptoms: selectedSymptoms ?? this.selectedSymptoms,
      flowIntensity: flowIntensity ?? this.flowIntensity,
      hormoneNotes: hormoneNotes ?? this.hormoneNotes,
    );
  }
}

class CycleTrackerNotifier extends Notifier<CycleTrackerState> {
  @override
  CycleTrackerState build() {
    return CycleTrackerState(
      lastPeriodStartDate: DateTime.now(),
      averageCycleLength: 28,
      irregularCycleMode: true,
      selectedSymptoms: const {},
      flowIntensity: 'Not logged',
      hormoneNotes: '',
    );
  }

  void setLastPeriodStartDate(DateTime date) {
    final currentStart = _dateOnly(state.lastPeriodStartDate);
    final newStart = _dateOnly(date);
    final changedDay = newStart != currentStart;
    final endDate = changedDay ? null : state.lastPeriodEndDate;
    final previousPeriods = state.loggedPeriods
        .where((period) => _dateOnly(period.startDate) != currentStart)
        .toList();
    final updatedPeriods = [
      ...previousPeriods,
      LoggedPeriod(startDate: date, endDate: endDate),
    ]..sort((a, b) => b.startDate.compareTo(a.startDate));
    state = state.copyWith(
      lastPeriodStartDate: date,
      lastPeriodEndDate: endDate,
      clearLastPeriodEndDate: changedDay,
      periodHistory: updatedPeriods,
    );
  }

  void setLastPeriodDates({
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final start = _dateOnly(startDate);
    final end = _dateOnly(endDate);
    if (end.isBefore(start)) {
      throw ArgumentError.value(
        endDate,
        'endDate',
        'Bleeding end date cannot be before start date.',
      );
    }
    final previousPeriods = state.loggedPeriods
        .where(
          (period) =>
              _dateOnly(period.startDate) !=
              _dateOnly(state.lastPeriodStartDate),
        )
        .toList();
    if (previousPeriods.any(
      (period) => !_dateOnly(period.startDate).isBefore(start),
    )) {
      throw ArgumentError.value(
        startDate,
        'startDate',
        'The latest period must be later than logged earlier periods.',
      );
    }
    final updatedPeriods = [
      ...previousPeriods,
      LoggedPeriod(startDate: startDate, endDate: endDate),
    ]..sort((a, b) => b.startDate.compareTo(a.startDate));
    state = state.copyWith(
      lastPeriodStartDate: startDate,
      lastPeriodEndDate: endDate,
      periodHistory: updatedPeriods,
    );
  }

  void _applyPeriodHistory(List<LoggedPeriod> periods) {
    periods.sort(
      (a, b) => _dateOnly(b.startDate).compareTo(_dateOnly(a.startDate)),
    );
    if (periods.isEmpty) {
      state = state.copyWith(
        lastPeriodStartDate: _dateOnly(DateTime.now()),
        clearLastPeriodEndDate: true,
        periodHistory: const [],
      );
      return;
    }
    final latest = periods.first;
    state = state.copyWith(
      lastPeriodStartDate: latest.startDate,
      lastPeriodEndDate: latest.endDate,
      clearLastPeriodEndDate: latest.endDate == null,
      periodHistory: periods,
    );
  }

  void setPeriodStatus(DateTime date, {required bool isPeriod}) {
    final day = _dateOnly(date);
    final periods = state.loggedPeriods;
    final matchingIndex = periods.indexWhere(
      (period) => period.coversDate(day),
    );

    if (!isPeriod) {
      if (matchingIndex < 0 || !periods[matchingIndex].containsDate(day)) {
        return;
      }
      final period = periods[matchingIndex];
      final start = _dateOnly(period.startDate);
      final end = _dateOnly(period.endDate ?? period.startDate);
      final updated = List<LoggedPeriod>.of(periods)..removeAt(matchingIndex);

      if (day == start && day == end) {
        _applyPeriodHistory(updated);
        return;
      }
      if (day == start) {
        updated.add(
          LoggedPeriod(
            startDate: start.add(const Duration(days: 1)),
            endDate: period.endDate,
            excludedDates: period.excludedDates,
          ),
        );
      } else if (day == end) {
        updated.add(
          LoggedPeriod(
            startDate: period.startDate,
            endDate: end.subtract(const Duration(days: 1)),
            excludedDates: period.excludedDates,
          ),
        );
      } else {
        updated.add(
          LoggedPeriod(
            startDate: period.startDate,
            endDate: period.endDate,
            excludedDates: {...period.excludedDates, day},
          ),
        );
      }
      _applyPeriodHistory(updated);
      return;
    }

    if (matchingIndex >= 0) {
      final period = periods[matchingIndex];
      if (period.containsDate(day)) return;
      final updated = List<LoggedPeriod>.of(periods);
      updated[matchingIndex] = LoggedPeriod(
        startDate: period.startDate,
        endDate: period.endDate,
        excludedDates: period.excludedDates
            .where((excluded) => _dateOnly(excluded) != day)
            .toSet(),
      );
      _applyPeriodHistory(updated);
      return;
    }

    final touchingPeriods = periods.where((period) {
      final start = _dateOnly(period.startDate);
      final end = _dateOnly(period.endDate ?? period.startDate);
      return start.subtract(const Duration(days: 1)) == day ||
          end.add(const Duration(days: 1)) == day;
    }).toList();
    final startDates = [
      day,
      ...touchingPeriods.map((period) => _dateOnly(period.startDate)),
    ];
    final endDates = [
      day,
      ...touchingPeriods.map(
        (period) => _dateOnly(period.endDate ?? period.startDate),
      ),
    ];
    final excludedDates = touchingPeriods
        .expand((period) => period.excludedDates)
        .toSet();
    final updated =
        periods.where((period) => !touchingPeriods.contains(period)).toList()
          ..add(
            LoggedPeriod(
              startDate: startDates.reduce((a, b) => a.isBefore(b) ? a : b),
              endDate: endDates.reduce((a, b) => a.isAfter(b) ? a : b),
              excludedDates: excludedDates,
            ),
          );
    _applyPeriodHistory(updated);
  }

  void setAverageCycleLength(int length) {
    if (length >= 21 && length <= 60) {
      state = state.copyWith(averageCycleLength: length);
    }
  }

  void setIrregularCycleMode(bool enabled) {
    state = state.copyWith(irregularCycleMode: enabled);
  }

  void toggleSymptom(String symptom) {
    final updated = Set<String>.from(state.selectedSymptoms);
    if (updated.contains(symptom)) {
      updated.remove(symptom);
    } else {
      updated.add(symptom);
    }
    state = state.copyWith(selectedSymptoms: updated);
  }

  void clearSymptoms() {
    state = state.copyWith(selectedSymptoms: <String>{});
  }

  void setFlowIntensity(String flow) {
    state = state.copyWith(flowIntensity: flow);
  }

  void setHormoneNotes(String notes) {
    state = state.copyWith(hormoneNotes: notes.trim());
  }
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

final cycleTrackerProvider =
    NotifierProvider<CycleTrackerNotifier, CycleTrackerState>(() {
      return CycleTrackerNotifier();
    });
