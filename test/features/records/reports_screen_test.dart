import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/core/contracts/database_service.dart';
import 'package:prenest/core/di.dart';
import 'package:prenest/core/models/medical_report.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/demo/demo_report_seeder.dart';
import 'package:prenest/features/records/report_document_screen.dart';
import 'package:prenest/features/records/reports_screen.dart';
import 'package:printing/printing.dart';

void main() {
  testWidgets(
    'reports are grouped from persistence and details preserve missing results',
    (tester) async {
      tester.view.physicalSize = const Size(420, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final database = _MemoryDatabase(DemoReportSeeder.historicalReports);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseServiceProvider.overrideWithValue(database)],
          child: const MaterialApp(home: Scaffold(body: ReportsScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('4 reports'), findsNWidgets(2));
      expect(find.text('SYNTHETIC DEMO'), findsNWidgets(8));
      expect(find.textContaining('_05_NEW'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey('report-card-demo_female_report_02')),
      );
      await tester.pumpAndSettle();

      final detailsSheet = find.byType(BottomSheet);
      expect(
        find.descendant(
          of: detailsSheet,
          matching: find.text('Female_Antenatal_02_HB.pdf'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('view-original-demo_female_report_02')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: detailsSheet,
          matching: find.text('Second trimester'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: detailsSheet, matching: find.text('Week 18')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: detailsSheet, matching: find.text('Hemoglobin')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: detailsSheet, matching: find.text('WBC Count')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: detailsSheet,
          matching: find.text('Platelet Count'),
        ),
        findsNothing,
      );
      final viewOriginal = find.byKey(
        const ValueKey('view-original-demo_female_report_02'),
      );
      await tester.ensureVisible(viewOriginal);
      await tester.tap(viewOriginal);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ReportDocumentScreen), findsOneWidget);
      expect(find.byType(PdfPreview), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _MemoryDatabase implements DatabaseService {
  _MemoryDatabase(Iterable<MedicalReport> reports)
    : _reports = List.of(reports);

  final List<MedicalReport> _reports;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> saveReport(MedicalReport report) async {
    _reports.add(report);
  }

  @override
  Future<void> seedReportsOnce(
    String seedKey,
    List<MedicalReport> reports,
  ) async {
    if (_reports.isEmpty) _reports.addAll(reports);
  }

  @override
  Future<List<MedicalReport>> getReportsByPerson(String personId) async =>
      _reports.where((report) => report.personId == personId).toList();

  @override
  Future<List<MedicalReport>> getAllReports() async => List.of(_reports);

  @override
  Future<List<VerifiedResult>> getAllVerifiedResults() async => _reports
      .expand((report) => report.toVerifiedResults())
      .toList(growable: false);

  @override
  Future<void> close() async {}
}
