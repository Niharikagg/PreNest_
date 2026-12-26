import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/app/providers.dart';
import 'package:prenest/app/router.dart';
import 'package:prenest/core/contracts/database_service.dart';
import 'package:prenest/core/contracts/extraction_service.dart';
import 'package:prenest/core/models/extracted_field.dart';
import 'package:prenest/core/models/medical_report.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/guides/guides_screen.dart';
import 'package:prenest/features/records/records_screen.dart';
import 'package:prenest/features/records/reports_screen.dart';
import 'package:prenest/features/reports/capture/scan_screen.dart';
import 'package:prenest/features/timeline/timeline_screen.dart';
import 'package:prenest/features/trends/trends_screen.dart';
import 'package:prenest/features/verify/verify_controller.dart';

void main() {
  testWidgets('debug preview opens role setup without resetting onboarding', (
    tester,
  ) async {
    setOnboardingCompletedForRouter(true);
    addTearDown(() => setOnboardingCompletedForRouter(false));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseServiceProvider.overrideWithValue(_EmptyDatabaseService()),
          extractionServiceProvider.overrideWithValue(
            _EmptyExtractionService(),
          ),
        ],
        child: MaterialApp.router(routerConfig: appRouter),
      ),
    );
    appRouter.go('/onboarding?preview=true');
    await tester.pump();
    await tester.pump();

    expect(find.text('Welcome to PreNest'), findsOneWidget);
    expect(isOnboardingCompletedCached, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('verification route provides Material for report form fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseServiceProvider.overrideWithValue(_EmptyDatabaseService()),
          extractionServiceProvider.overrideWithValue(
            _EmptyExtractionService(),
          ),
        ],
        child: MaterialApp.router(routerConfig: appRouter),
      ),
    );
    appRouter.go(
      '/verify',
      extra: SelectedReportDocument(
        id: 'route-material-test',
        path: 'report.png',
        fileName: 'report.png',
        bytes: Uint8List(0),
        ocrImagePath: 'report.png',
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(
      find.byKey(const ValueKey('verified-report-date')),
      findsOneWidget,
      reason: 'Current route: ${appRouter.routeInformationProvider.value.uri}',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Five-tab shell preserves legacy routes', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    appRouter.go('/vault-home');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseServiceProvider.overrideWithValue(_EmptyDatabaseService()),
        ],
        child: MaterialApp.router(routerConfig: appRouter),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app-bottom-navigation')), findsOneWidget);
    expect(find.text('Vault'), findsWidgets);
    expect(find.byTooltip('Scan'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Trend Analysis'), findsOneWidget);
    final navBounds = tester.getRect(
      find.byKey(const ValueKey('app-bottom-navigation')),
    );
    expect(
      tester
          .getRect(find.byKey(const ValueKey('scanner-nav-action')))
          .center
          .dx,
      closeTo(navBounds.center.dx, 1),
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('scanner-nav-label'))).bottom,
      lessThanOrEqualTo(navBounds.bottom),
    );
    expect(appRouter.namedLocation('today'), '/today');
    expect(appRouter.namedLocation('care'), '/care');
    expect(appRouter.namedLocation('together'), '/together');
    expect(appRouter.namedLocation('learn'), '/learn');
    expect(appRouter.namedLocation('vaultHome'), '/vault-home');
    expect(appRouter.namedLocation('scan'), '/scan');
    expect(appRouter.namedLocation('reports'), '/reports');
    expect(appRouter.namedLocation('records'), '/records');
    expect(appRouter.namedLocation('verify'), '/verify');
    expect(appRouter.namedLocation('trends'), '/trends');
    expect(tester.takeException(), isNull);

    const tabRoutes = ['/today', '/care', '/together', '/learn', '/vault-home'];
    const tabNames = ['today', 'care', 'together', 'learn', 'vault'];
    for (var index = 0; index < tabRoutes.length; index++) {
      appRouter.go(tabRoutes[index]);
      await tester.pumpAndSettle();
      expect(find.byTooltip('AI Advisor'), findsOneWidget);
      expect(
        tester
            .widget<Semantics>(
              find.byKey(ValueKey('shell-nav-item-${tabNames[index]}')),
            )
            .properties
            .selected,
        isTrue,
      );
      expect(
        tester.takeException(),
        isNull,
        reason: 'Route ${tabRoutes[index]}',
      );
    }

    appRouter.go('/learn');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Period & PCOS'));
    await tester.pumpAndSettle();
    expect(find.byType(GuidesScreen), findsOneWidget);
    expect(find.text('Period & PCOS'), findsOneWidget);
    expect(find.text('PCOS & Healthy Habits'), findsOneWidget);
    expect(find.text('Pregnancy Danger Signs'), findsNothing);
    expect(find.text('Articles & Guides Library'), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('WHO • MoHFW • NHM • ACOG • ASRM'), findsNothing);

    tester.view.physicalSize = const Size(800, 600);
    appRouter.go('/today');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Journey'));
    await tester.pumpAndSettle();
    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(find.text('Articles & Guides Library'), findsNothing);
    expect(find.byTooltip('AI Advisor'), findsOneWidget);

    appRouter.go('/vault-home');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Scan'));
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsOneWidget);
    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey('shell-nav-item-scan')))
          .properties
          .selected,
      isTrue,
    );
    expect(find.text('Scan with Camera'), findsOneWidget);
    expect(find.text('Choose from Gallery'), findsOneWidget);
    expect(find.text('Take a Photo'), findsNothing);
    expect(find.text('Historical reports'), findsNothing);
    appRouter.go('/verify');
    await tester.pumpAndSettle();
    expect(find.byTooltip('AI Advisor'), findsNothing);
    expect(find.byKey(const ValueKey('app-bottom-navigation')), findsOneWidget);

    appRouter.go('/vault-home');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportsScreen), findsOneWidget);

    appRouter.go('/vault-home');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trend Analysis'));
    await tester.pumpAndSettle();
    expect(find.byType(TrendsScreen), findsOneWidget);

    appRouter.go('/records');
    await tester.pumpAndSettle();
    expect(find.byType(RecordsScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('app-bottom-navigation')), findsOneWidget);
  });
}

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

class _EmptyExtractionService implements ExtractionService {
  @override
  Future<List<ExtractedField>> extract(File _) async => const [];
}
