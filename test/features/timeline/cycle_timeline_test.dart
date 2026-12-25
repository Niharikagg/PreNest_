import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/core/contracts/database_service.dart';
import 'package:prenest/core/di.dart';
import 'package:prenest/core/models/medical_report.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/cycle/cycle_tracker_provider.dart';
import 'package:prenest/features/onboarding/mode_selection_state.dart';
import 'package:prenest/features/timeline/timeline_screen.dart';

class _EmptyDatabaseService implements DatabaseService {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> saveReport(MedicalReport report) async {}

  @override
  Future<void> seedReportsOnce(
    String seedKey,
    List<MedicalReport> reports,
  ) async {}

  @override
  Future<List<MedicalReport>> getReportsByPerson(String personId) async => [];

  @override
  Future<List<MedicalReport>> getAllReports() async => [];

  @override
  Future<List<VerifiedResult>> getAllVerifiedResults() async => [];

  @override
  Future<void> close() async {}
}

void main() {
  testWidgets('period timeline shows the segmented cycle phase ring', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        databaseServiceProvider.overrideWithValue(_EmptyDatabaseService()),
      ],
    );
    addTearDown(container.dispose);
    final today = DateTime.now();
    final startDate = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(const Duration(days: 10));
    container
        .read(modeSelectionProvider.notifier)
        .selectMode(PreNestMode.periodTracker);
    container
        .read(cycleTrackerProvider.notifier)
        .setLastPeriodDates(
          startDate: startDate,
          endDate: startDate.add(const Duration(days: 3)),
        );
    container.read(cycleTrackerProvider.notifier).setAverageCycleLength(28);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: TimelineScreen()),
      ),
    );
    await tester.ensureVisible(find.byKey(const ValueKey('cycle-phase-ring')));

    expect(find.text('Journey'), findsOneWidget);
    expect(find.text('Period Tracker ▾'), findsOneWidget);
    expect(find.byKey(const ValueKey('cycle-phase-ring')), findsOneWidget);
    final todayCell = tester.widget<Container>(
      find.byKey(
        ValueKey('calendar-day-${today.year}-${today.month}-${today.day}'),
      ),
    );
    expect(
      (todayCell.decoration! as BoxDecoration).color,
      const Color(0xFFE7F4F2),
    );
    expect(find.text('cycle day'), findsNothing);
    expect(find.text('Menstrual'), findsOneWidget);
    expect(find.text('Days 1–4'), findsOneWidget);
    expect(find.text('Follicular'), findsOneWidget);
    expect(find.text('Ovulation'), findsNWidgets(2));
    expect(find.text('Luteal'), findsOneWidget);
    expect(
      find.textContaining('Menstrual days are marked on the follicular arc'),
      findsOneWidget,
    );
    expect(find.text('Next period'), findsOneWidget);
    expect(find.textContaining('not reliable contraception'), findsNothing);
    expect(find.text('Follicular phase • Cycle day 11'), findsOneWidget);
    expect(
      find.text(
        'If your energy picks up, use it for focused work or more challenging workouts.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Daily Partner Cue'), findsNothing);
    expect(find.textContaining('Individual Mode'), findsNothing);
    expect(find.text('Stage Checklist'), findsNothing);
    expect(find.byTooltip('Switch partner'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('calendar marks selected period days and updates cycle data', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        databaseServiceProvider.overrideWithValue(_EmptyDatabaseService()),
      ],
    );
    addTearDown(container.dispose);
    final today = DateTime.now();
    final startDate = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(const Duration(days: 2));
    final endDate = DateTime(today.year, today.month, today.day);
    container
        .read(modeSelectionProvider.notifier)
        .selectMode(PreNestMode.periodTracker);
    container
        .read(cycleTrackerProvider.notifier)
        .setLastPeriodDates(startDate: startDate, endDate: endDate);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: TimelineScreen()),
      ),
    );
    await tester.ensureVisible(find.text('Expand'));
    await tester.tap(find.text('Expand'));
    await tester.pumpAndSettle();

    expect(find.text('Stage Checklist'), findsNothing);
    expect(find.text('Calendar schedule & milestone status'), findsNothing);
    expect(find.text('Journey'), findsNothing);
    expect(find.text('Explore & Tools'), findsNothing);
    expect(find.text('Log an earlier period'), findsNothing);
    expect(
      find.text(
        'Ovulation and luteal timing vary; these estimates are not reliable contraception.',
      ),
      findsNothing,
    );

    var displayedMonth = DateTime(today.year, today.month);
    final earlierStart = startDate.subtract(const Duration(days: 27));
    final earlierEnd = earlierStart.add(const Duration(days: 2));

    Future<void> showMonthFor(DateTime date) async {
      final targetMonthIndex = date.year * 12 + date.month;
      var currentMonthIndex = displayedMonth.year * 12 + displayedMonth.month;
      while (currentMonthIndex != targetMonthIndex) {
        final previous = currentMonthIndex > targetMonthIndex;
        final monthButton = find.byTooltip(
          previous ? 'Previous month' : 'Next month',
        );
        await tester.ensureVisible(monthButton);
        await tester.tap(monthButton);
        await tester.pumpAndSettle();
        displayedMonth = DateTime(
          displayedMonth.year,
          displayedMonth.month + (previous ? -1 : 1),
        );
        currentMonthIndex = displayedMonth.year * 12 + displayedMonth.month;
      }
    }

    for (var offset = 0; offset < 3; offset++) {
      final periodDate = earlierStart.add(Duration(days: offset));
      await showMonthFor(periodDate);
      final dateCellKey = ValueKey(
        'calendar-day-${periodDate.year}-${periodDate.month}-${periodDate.day}',
      );
      await tester.ensureVisible(find.byKey(dateCellKey));
      await tester.tap(find.byKey(dateCellKey));
      await tester.pumpAndSettle();
      expect(find.text('Period'), findsOneWidget);
      expect(find.text('Not period'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Period'));
      await tester.pumpAndSettle();
    }

    final updatedCycle = container.read(cycleTrackerProvider);
    expect(updatedCycle.lastPeriodStartDate, startDate);
    expect(updatedCycle.lastPeriodEndDate, endDate);
    expect(updatedCycle.periodHistory, hasLength(2));
    expect(updatedCycle.loggedPeriods.last.startDate, earlierStart);
    expect(updatedCycle.loggedPeriods.last.endDate, earlierEnd);
    expect(updatedCycle.averageCycleLength, 27);
    expect(find.text('Days 1–3'), findsOneWidget);

    final selectedCell = tester.widget<Container>(
      find.byKey(
        ValueKey(
          'calendar-day-${earlierEnd.year}-${earlierEnd.month}-${earlierEnd.day}',
        ),
      ),
    );
    final selectedDecoration = selectedCell.decoration! as BoxDecoration;
    expect(selectedDecoration.color, const Color(0xFFB2244B));
    expect(selectedDecoration.boxShadow?.single.color, const Color(0xFF7E1936));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Stage Checklist'), findsNothing);
    expect(find.textContaining('phase • Cycle day'), findsOneWidget);
    expect(container.read(cycleTrackerProvider).averageCycleLength, 27);
    expect(tester.takeException(), isNull);
  });
}
