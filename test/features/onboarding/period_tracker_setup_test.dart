import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:prenest/features/cycle/cycle_tracker_provider.dart';
import 'package:prenest/features/onboarding/mode_select_screen.dart';
import 'package:prenest/features/onboarding/mode_selection_state.dart';

void main() {
  testWidgets('collects period date and cycle length on separate steps', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: '/mode',
      routes: [
        GoRoute(
          path: '/mode',
          builder: (context, state) => const ModeSelectScreen(),
        ),
        GoRoute(
          path: '/today',
          builder: (context, state) => const Scaffold(body: Text('Today')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    expect(tester.takeException(), isNull, reason: 'initial setup step');
    await tester.enterText(find.byType(TextField), 'Ava');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'name step');
    await tester.tap(find.text('Period Tracker').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'period tracker step');

    expect(find.text('When did your last period start?'), findsOneWidget);
    expect(find.text('Last day of bleeding'), findsOneWidget);
    expect(find.text('What is your average cycle length?'), findsNothing);
    expect(find.byKey(const ValueKey('average-cycle-length')), findsNothing);
    expect(find.text('Skip for now'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(
            find.ancestor(
              of: find.text('Next'),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.text('Tap to select date'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'date picker');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'selected period date');

    expect(
      tester
          .widget<FilledButton>(
            find.ancestor(
              of: find.text('Next'),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Tap to select date'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'bleeding end date picker');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'cycle length step');
    expect(find.text('When did your last period start?'), findsNothing);
    expect(find.text('What is your usual cycle length?'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('average-cycle-length')),
      '30',
    );
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'average cycle length');
    await tester.tap(find.text('Complete Setup & Enter PreNest'));
    await tester.pumpAndSettle();

    final cycle = container.read(cycleTrackerProvider);
    final today = DateTime.now();
    expect(
      cycle.lastPeriodStartDate,
      DateTime(today.year, today.month, today.day),
    );
    expect(
      cycle.lastPeriodEndDate,
      DateTime(today.year, today.month, today.day),
    );
    expect(cycle.menstrualDurationDays, 1);
    expect(cycle.averageCycleLength, 30);
    expect(
      container.read(modeSelectionProvider).selectedMode,
      PreNestMode.periodTracker,
    );
  });
}
