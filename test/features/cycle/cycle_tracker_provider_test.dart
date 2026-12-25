import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/features/cycle/cycle_tracker_provider.dart';

void main() {
  test('counts bleeding start and end dates inclusively', () {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final startDate = todayDate.subtract(const Duration(days: 4));
    final state = CycleTrackerState(
      lastPeriodStartDate: startDate,
      lastPeriodEndDate: todayDate,
      selectedSymptoms: const {},
    );

    expect(state.menstrualDurationDays, 5);
  });

  test('period status merges adjacent days and supports corrections', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final startDate = todayDate.subtract(const Duration(days: 3));
    final endDate = todayDate.subtract(const Duration(days: 2));
    final notifier = container.read(cycleTrackerProvider.notifier);
    notifier.setLastPeriodDates(startDate: startDate, endDate: endDate);

    final adjacentDate = todayDate.subtract(const Duration(days: 1));
    notifier.setPeriodStatus(adjacentDate, isPeriod: true);
    var cycle = container.read(cycleTrackerProvider);
    expect(cycle.loggedPeriods.single.startDate, startDate);
    expect(cycle.loggedPeriods.single.endDate, adjacentDate);
    expect(cycle.menstrualDurationDays, 3);

    final middleDate = todayDate.subtract(const Duration(days: 2));
    notifier.setPeriodStatus(middleDate, isPeriod: false);
    cycle = container.read(cycleTrackerProvider);
    expect(cycle.loggedPeriods.single.containsDate(middleDate), isFalse);
    expect(cycle.menstrualDurationDays, 2);

    notifier.setPeriodStatus(middleDate, isPeriod: true);
    cycle = container.read(cycleTrackerProvider);
    expect(cycle.loggedPeriods.single.containsDate(middleDate), isTrue);
    expect(cycle.menstrualDurationDays, 3);

    notifier.setPeriodStatus(startDate, isPeriod: false);
    notifier.setPeriodStatus(middleDate, isPeriod: false);
    notifier.setPeriodStatus(adjacentDate, isPeriod: false);
    cycle = container.read(cycleTrackerProvider);
    expect(cycle.loggedPeriods, isEmpty);
    expect(cycle.lastPeriodStartDate, todayDate);
  });

  test('recalculates the average cycle from logged period start dates', () {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final latestStart = todayDate.subtract(const Duration(days: 20));
    final previousStart = todayDate.subtract(const Duration(days: 50));
    final oldestStart = todayDate.subtract(const Duration(days: 77));
    final latestEnd = latestStart.add(const Duration(days: 2));
    final previousEnd = previousStart.add(const Duration(days: 4));
    final oldestEnd = oldestStart.add(const Duration(days: 1));
    final state = CycleTrackerState(
      lastPeriodStartDate: latestStart,
      lastPeriodEndDate: latestEnd,
      averageCycleLength: 28,
      periodHistory: [
        LoggedPeriod(startDate: latestStart, endDate: latestEnd),
        LoggedPeriod(startDate: previousStart, endDate: previousEnd),
        LoggedPeriod(startDate: oldestStart, endDate: oldestEnd),
      ],
      selectedSymptoms: const {},
    );

    expect(state.averageCycleLength, 29);
    expect(state.menstrualDurationDays, 3);
    expect(state.estimatedOvulationCycleDay, 15);
    expect(
      state.nextPeriodStartDate,
      latestStart.add(const Duration(days: 29)),
    );
    expect(
      state.estimatedOvulationDate,
      latestStart.add(const Duration(days: 14)),
    );
    expect(
      state.estimatedLutealStartDate,
      latestStart.add(const Duration(days: 15)),
    );
  });

  test('projects cycle day, ovulation, luteal phase, and next period', () {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final lastPeriod = todayDate.subtract(const Duration(days: 10));
    final state = CycleTrackerState(
      lastPeriodStartDate: lastPeriod,
      averageCycleLength: 28,
      selectedSymptoms: const {},
    );

    expect(state.currentCycleDay, 11);
    expect(state.estimatedOvulationCycleDay, 14);
    expect(
      state.estimatedOvulationDate,
      lastPeriod.add(const Duration(days: 13)),
    );
    expect(
      state.estimatedLutealStartDate,
      lastPeriod.add(const Duration(days: 14)),
    );
    expect(state.nextPeriodStartDate, lastPeriod.add(const Duration(days: 28)));
    expect(state.currentCyclePhase, 'Follicular phase');

    final ovulationState = CycleTrackerState(
      lastPeriodStartDate: todayDate.subtract(const Duration(days: 13)),
      averageCycleLength: 28,
      selectedSymptoms: const {},
    );
    expect(ovulationState.currentCyclePhase, 'Around ovulation');

    final lutealState = CycleTrackerState(
      lastPeriodStartDate: todayDate.subtract(const Duration(days: 14)),
      averageCycleLength: 28,
      selectedSymptoms: const {},
    );
    expect(lutealState.currentCyclePhase, 'Luteal phase');
  });

  test('identifies menstrual days before the follicular phase', () {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final state = CycleTrackerState(
      lastPeriodStartDate: todayDate,
      lastPeriodEndDate: todayDate.add(const Duration(days: 3)),
      averageCycleLength: 28,
      selectedSymptoms: const {},
    );

    expect(state.currentCycleDay, 1);
    expect(state.currentCyclePhase, 'Menstrual phase');
  });

  test('rolls estimates forward by complete average cycles', () {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final lastPeriod = todayDate.subtract(const Duration(days: 35));
    final state = CycleTrackerState(
      lastPeriodStartDate: lastPeriod,
      averageCycleLength: 28,
      selectedSymptoms: const {},
    );

    expect(state.currentCycleDay, 8);
    expect(
      state.currentCycleStartDate,
      lastPeriod.add(const Duration(days: 28)),
    );
    expect(state.nextPeriodStartDate, lastPeriod.add(const Duration(days: 56)));
  });
}
