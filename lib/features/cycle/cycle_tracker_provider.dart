import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  LoggedPeriod({
    String? id,
    required this.startDate,
    this.endDate,
    this.excludedDates = const {},
    this.flowIntensity = 'Medium',
  }) : id = id ?? _defaultPeriodId(startDate);

  final String id;
  final DateTime startDate;
  final DateTime? endDate;
  final Set<DateTime> excludedDates;
  final String flowIntensity;

  static String _defaultPeriodId(DateTime start) =>
      'period_${start.year}_${start.month.toString().padLeft(2, '0')}_${start.day.toString().padLeft(2, '0')}';

  bool coversDate(DateTime date) {
    final day = _dateOnly(date);
    final start = _dateOnly(startDate);
    final end = endDate == null ? start : _dateOnly(endDate!);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  bool containsDate(DateTime date) =>
      coversDate(date) &&
      !excludedDates.any((excluded) => _dateOnly(excluded) == _dateOnly(date));

  int get durationDays {
    final start = _dateOnly(startDate);
    final end = _dateOnly(endDate ?? startDate);
    final excluded = excludedDates.where((date) {
      final day = _dateOnly(date);
      return !day.isBefore(start) && !day.isAfter(end);
    }).length;
    final raw = end.difference(start).inDays + 1 - excluded;
    return raw > 0 ? raw : 1;
  }

  bool overlapsMonth(int year, int month) {
    final monthStart = DateTime(year, month, 1);
    final monthEnd = DateTime(year, month + 1, 0);
    final start = _dateOnly(startDate);
    final end = _dateOnly(endDate ?? startDate);
    return !end.isBefore(monthStart) && !start.isAfter(monthEnd);
  }

  LoggedPeriod copyWith({
    String? id,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    Set<DateTime>? excludedDates,
    String? flowIntensity,
  }) {
    return LoggedPeriod(
      id: id ?? this.id,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      excludedDates: excludedDates ?? this.excludedDates,
      flowIntensity: flowIntensity ?? this.flowIntensity,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'startDate': _dateOnly(startDate).toIso8601String(),
    'endDate': endDate == null ? null : _dateOnly(endDate!).toIso8601String(),
    'excludedDates': excludedDates
        .map((d) => _dateOnly(d).toIso8601String())
        .toList(growable: false),
    'flowIntensity': flowIntensity,
  };

  factory LoggedPeriod.fromJson(Map<String, dynamic> json) {
    final startRaw = json['startDate'] as String?;
    final start = startRaw == null
        ? _dateOnly(DateTime.now())
        : _dateOnly(DateTime.tryParse(startRaw) ?? DateTime.now());
    final endRaw = json['endDate'] as String?;
    final end = endRaw == null ? null : DateTime.tryParse(endRaw);
    final excludedRaw = json['excludedDates'];
    final excluded = <DateTime>{};
    if (excludedRaw is List) {
      for (final item in excludedRaw) {
        if (item is String) {
          final parsed = DateTime.tryParse(item);
          if (parsed != null) excluded.add(_dateOnly(parsed));
        }
      }
    }
    return LoggedPeriod(
      id: json['id'] as String?,
      startDate: start,
      endDate: end == null ? null : _dateOnly(end),
      excludedDates: excluded,
      flowIntensity: json['flowIntensity'] as String? ?? 'Medium',
    );
  }
}

/// Calculated period, fertile window, and estimated ovulation dates for a given month.
class MonthFertilityProjection {
  const MonthFertilityProjection({
    required this.year,
    required this.month,
    required this.periodDays,
    required this.fertileDays,
    required this.estimatedOvulationDays,
    required this.estimatedCycleLength,
    required this.irregularCycleMode,
  });

  final int year;
  final int month;
  final Set<DateTime> periodDays;
  final Set<DateTime> fertileDays;
  final Set<DateTime> estimatedOvulationDays;
  final int estimatedCycleLength;
  final bool irregularCycleMode;

  bool isPeriodDay(DateTime date) => periodDays.contains(_dateOnly(date));
  bool isFertileDay(DateTime date) => fertileDays.contains(_dateOnly(date));
  bool isOvulationDay(DateTime date) =>
      estimatedOvulationDays.contains(_dateOnly(date));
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

  /// Returns all logged period entries overlapping the specified [year]/[month].
  List<LoggedPeriod> entriesForMonth(int year, int month) {
    final matches = loggedPeriods
        .where((period) => period.overlapsMonth(year, month))
        .toList();
    matches.sort(
      (a, b) => _dateOnly(a.startDate).compareTo(_dateOnly(b.startDate)),
    );
    return matches;
  }

  /// Derives logged period days, fertile window (`ovulation - 5` to `ovulation + 1`),
  /// and estimated ovulation day (`nextExpectedStart - 14`) for the specified month.
  ///
  /// Uses all logged period start dates to anchor past/current cycles and projects
  /// upcoming cycles forward using [averageCycleLength] (default 28 days).
  MonthFertilityProjection ovulationAndFertileWindowForMonth(
    int year,
    int month,
  ) {
    final monthStart = DateTime(year, month, 1);
    final monthEnd = DateTime(year, month + 1, 0);
    final cycleLen = averageCycleLength.clamp(21, 60);
    final periodDays = <DateTime>{};
    final fertileDays = <DateTime>{};
    final ovulationDays = <DateTime>{};

    // 1. Collect all actual logged bleeding days in this month.
    for (final period in loggedPeriods) {
      final start = _dateOnly(period.startDate);
      final end = _dateOnly(period.endDate ?? period.startDate);
      for (
        var day = start;
        !day.isAfter(end);
        day = day.add(const Duration(days: 1))
      ) {
        if (!day.isBefore(monthStart) &&
            !day.isAfter(monthEnd) &&
            period.containsDate(day)) {
          periodDays.add(day);
        }
      }
    }

    // 2. Build sorted unique cycle start anchors (past logged + projected future/past).
    final loggedStarts =
        loggedPeriods.map((p) => _dateOnly(p.startDate)).toSet().toList()
          ..sort();

    final anchors = <DateTime>[];
    if (loggedStarts.isNotEmpty) {
      anchors.addAll(loggedStarts);
      // Project a few cycles before the earliest anchor if browsing earlier months.
      var back = loggedStarts.first.subtract(Duration(days: cycleLen));
      while (!back.isBefore(
        monthStart.subtract(Duration(days: cycleLen * 2)),
      )) {
        anchors.insert(0, back);
        back = back.subtract(Duration(days: cycleLen));
      }
      // Project cycles forward from the latest anchor through after monthEnd.
      var forward = loggedStarts.last.add(Duration(days: cycleLen));
      final forwardLimit = monthEnd.add(Duration(days: cycleLen * 2));
      while (!forward.isAfter(forwardLimit)) {
        anchors.add(forward);
        forward = forward.add(Duration(days: cycleLen));
      }
    } else {
      final base = _dateOnly(lastPeriodStartDate);
      anchors.add(base);
    }

    // 3. For each consecutive cycle interval, compute estimated ovulation day
    // (`nextStart - 14 days`) and fertile window (`ovulation - 5` to `ovulation + 1`).
    for (var i = 0; i < anchors.length - 1; i++) {
      final nextStart = anchors[i + 1];
      final ovulation = nextStart.subtract(const Duration(days: 14));
      if (!ovulation.isBefore(monthStart) && !ovulation.isAfter(monthEnd)) {
        ovulationDays.add(ovulation);
      }
      for (var offset = -5; offset <= 1; offset++) {
        final day = ovulation.add(Duration(days: offset));
        if (!day.isBefore(monthStart) && !day.isAfter(monthEnd)) {
          fertileDays.add(day);
        }
      }
    }

    return MonthFertilityProjection(
      year: year,
      month: month,
      periodDays: periodDays,
      fertileDays: fertileDays,
      estimatedOvulationDays: ovulationDays,
      estimatedCycleLength: cycleLen,
      irregularCycleMode: irregularCycleMode,
    );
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
  static const String _prefsHistoryKey = 'prenest_cycle_period_history_v1';
  static const String _prefsCycleLengthKey = 'prenest_cycle_avg_length_v1';
  static const String _prefsIrregularKey = 'prenest_cycle_irregular_mode_v1';

  bool _hydrated = false;

  @override
  CycleTrackerState build() {
    if (!_hydrated) {
      _hydrated = true;
      Future.microtask(_loadPersistedState);
    }
    return CycleTrackerState(
      lastPeriodStartDate: _dateOnly(DateTime.now()),
      averageCycleLength: 28,
      periodHistory: const [],
      irregularCycleMode: true,
      selectedSymptoms: const {},
      flowIntensity: 'Not logged',
      hormoneNotes: '',
    );
  }

  Future<void> _loadPersistedState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawHistory = prefs.getString(_prefsHistoryKey);
      final savedLen = prefs.getInt(_prefsCycleLengthKey);
      final savedIrregular = prefs.getBool(_prefsIrregularKey);

      List<LoggedPeriod>? loadedPeriods;
      if (rawHistory != null && rawHistory.isNotEmpty) {
        final decoded = jsonDecode(rawHistory);
        if (decoded is List) {
          loadedPeriods = decoded
              .whereType<Map<String, dynamic>>()
              .map(LoggedPeriod.fromJson)
              .toList();
          loadedPeriods.sort(
            (a, b) => _dateOnly(b.startDate).compareTo(_dateOnly(a.startDate)),
          );
        }
      }

      if (loadedPeriods != null && loadedPeriods.isNotEmpty) {
        final latest = loadedPeriods.first;
        state = state.copyWith(
          lastPeriodStartDate: latest.startDate,
          lastPeriodEndDate: latest.endDate,
          clearLastPeriodEndDate: latest.endDate == null,
          periodHistory: loadedPeriods,
          averageCycleLength: savedLen ?? state.usualCycleLength,
          irregularCycleMode: savedIrregular ?? state.irregularCycleMode,
        );
      } else if (savedLen != null || savedIrregular != null) {
        state = state.copyWith(
          averageCycleLength: savedLen ?? state.usualCycleLength,
          irregularCycleMode: savedIrregular ?? state.irregularCycleMode,
        );
      }
    } catch (_) {
      // Allow standalone tests/environments without platform channels.
    }
  }

  Future<void> _persistState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        state.loggedPeriods.map((p) => p.toJson()).toList(growable: false),
      );
      await prefs.setString(_prefsHistoryKey, encoded);
      await prefs.setInt(_prefsCycleLengthKey, state.usualCycleLength);
      await prefs.setBool(_prefsIrregularKey, state.irregularCycleMode);
    } catch (_) {
      // Allow standalone tests/environments without platform channels.
    }
  }

  List<LoggedPeriod> entriesForMonth(int year, int month) =>
      state.entriesForMonth(year, month);

  MonthFertilityProjection ovulationAndFertileWindowForMonth(
    int year,
    int month,
  ) => state.ovulationAndFertileWindowForMonth(year, month);

  /// Adds a new period entry or updates an existing entry matching [id] (or same
  /// start date). Works for any past or current month and persists locally.
  void addOrUpdatePeriodEntry({
    String? id,
    required DateTime startDate,
    DateTime? endDate,
    String flowIntensity = 'Medium',
  }) {
    final start = _dateOnly(startDate);
    final rawEnd = endDate == null ? null : _dateOnly(endDate);
    final normalizedEnd = (rawEnd != null && rawEnd.isBefore(start))
        ? start
        : rawEnd;
    final entryId = id ?? LoggedPeriod._defaultPeriodId(start);
    final newEntry = LoggedPeriod(
      id: entryId,
      startDate: start,
      endDate: normalizedEnd,
      flowIntensity: flowIntensity,
    );

    final existing = List<LoggedPeriod>.of(state.loggedPeriods);
    final idx = existing.indexWhere(
      (p) => p.id == entryId || (id == null && _dateOnly(p.startDate) == start),
    );
    if (idx >= 0) {
      existing[idx] = newEntry;
    } else {
      existing.add(newEntry);
    }
    _applyPeriodHistory(existing);
  }

  /// Deletes a logged period entry by [id] and recalculates cycle stats.
  void deletePeriodEntry(String id) {
    final updated = state.loggedPeriods.where((p) => p.id != id).toList();
    _applyPeriodHistory(updated);
  }

  /// Replaces local cycle data with Mother's synced snapshot entries (for Father view).
  void syncFromMotherEntries(
    List<LoggedPeriod> periods, {
    int? averageCycleLength,
    bool? irregularCycleMode,
  }) {
    final sorted = List<LoggedPeriod>.of(
      periods,
    )..sort((a, b) => _dateOnly(b.startDate).compareTo(_dateOnly(a.startDate)));
    final latest = sorted.isNotEmpty ? sorted.first : null;
    state = state.copyWith(
      lastPeriodStartDate: latest?.startDate ?? state.lastPeriodStartDate,
      lastPeriodEndDate: latest?.endDate,
      clearLastPeriodEndDate: latest == null || latest.endDate == null,
      periodHistory: sorted,
      averageCycleLength: averageCycleLength ?? state.usualCycleLength,
      irregularCycleMode: irregularCycleMode ?? state.irregularCycleMode,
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
    _persistState();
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
    _persistState();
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
      _persistState();
      return;
    }
    final latest = periods.first;
    state = state.copyWith(
      lastPeriodStartDate: latest.startDate,
      lastPeriodEndDate: latest.endDate,
      clearLastPeriodEndDate: latest.endDate == null,
      periodHistory: periods,
    );
    _persistState();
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
      _persistState();
    }
  }

  void setIrregularCycleMode(bool enabled) {
    state = state.copyWith(irregularCycleMode: enabled);
    _persistState();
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
