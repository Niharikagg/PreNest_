import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/features/calendar/shared_calendar_screen.dart';
import 'package:prenest/features/cycle/cycle_tracker_provider.dart';
import 'package:prenest/features/onboarding/mode_selection_state.dart';

void main() {
  testWidgets('calendar title follows the selected mode', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container
        .read(modeSelectionProvider.notifier)
        .selectMode(PreNestMode.pregnant);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SharedCalendarScreen()),
      ),
    );

    expect(find.text('Pregnancy calendar'), findsOneWidget);
    expect(find.text('Period'), findsNothing);
    expect(find.text('Not period'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows mode-specific period days without shared filters', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    container
        .read(modeSelectionProvider.notifier)
        .selectMode(PreNestMode.periodTracker);
    final startDate = DateTime(
      today.year,
      today.month,
      today.day > 2 ? today.day - 2 : 1,
    );
    container
        .read(cycleTrackerProvider.notifier)
        .setLastPeriodDates(startDate: startDate, endDate: today);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SharedCalendarScreen()),
      ),
    );

    expect(find.text('Period calendar'), findsOneWidget);
    expect(find.text('All Modes'), findsNothing);
    expect(find.text('Planning'), findsNothing);
    expect(find.text('Events'), findsNothing);

    for (final date in [
      startDate,
      startDate.add(const Duration(days: 1)),
      today,
    ]) {
      final cell = tester.widget<Container>(
        find.byKey(
          ValueKey(
            'shared-calendar-day-${date.year}-${date.month}-${date.day}',
          ),
        ),
      );
      expect(
        (cell.decoration! as BoxDecoration).color,
        const Color(0xFFB2244B),
      );
    }

    final startCell = find.byKey(
      ValueKey(
        'shared-calendar-day-${startDate.year}-${startDate.month}-${startDate.day}',
      ),
    );
    await tester.ensureVisible(startCell);
    await tester.tap(startCell);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'Period'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Not period'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Not period'));
    await tester.pumpAndSettle();
    expect(
      container
          .read(cycleTrackerProvider)
          .loggedPeriods
          .any((period) => period.containsDate(startDate)),
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });
}
