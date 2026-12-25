import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:prenest/core/models/medical_report.dart';
import 'package:prenest/core/models/report_test_result.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/demo/demo_report_seeder.dart';
import 'package:prenest/features/records/report_document_screen.dart';
import 'package:prenest/features/records/report_document_storage.dart';
import 'package:printing/printing.dart';

void main() {
  test(
    'all eight historical reports resolve to their original PDF assets',
    () async {
      final reports = DemoReportSeeder.historicalReports;
      expect(reports, hasLength(8));

      for (final report in reports) {
        final bytes = await loadOriginalReportDocument(report);
        expect(bytes.take(4).toList(), [
          0x25,
          0x50,
          0x44,
          0x46,
        ], reason: report.sourceName);
      }
    },
  );

  test(
    'new uploaded image resolves from app-private document storage',
    () async {
      final temporary = await Directory.systemTemp.createTemp(
        'report_document_view_test_',
      );
      addTearDown(() async {
        if (await temporary.exists()) await temporary.delete(recursive: true);
      });
      final support = Directory(p.join(temporary.path, 'support'));
      final bytes = Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]);
      final storage = ReportDocumentStorage(
        supportDirectoryProvider: () async => support,
      );
      final path = await storage.save(
        reportId: 'scanned_report',
        fileName: 'uploaded-photo.png',
        bytes: bytes,
      );
      final report = MedicalReport(
        id: 'scanned_report',
        personId: 'primary_user',
        reportDate: DateTime.utc(2026, 12, 11),
        stage: null,
        trimester: null,
        pregnancyWeek: null,
        sourceName: 'uploaded-photo.png',
        originalDocumentPath: path,
        provenance: RecordProvenance.userVerified,
        results: const [
          ReportTestResult(
            id: 'scanned_result',
            testNameStd: 'Hemoglobin',
            value: 11.7,
            unit: 'g/dL',
            status: VerificationStatus.confirmed,
            provenance: RecordProvenance.userVerified,
          ),
        ],
      );

      final loaded = await loadOriginalReportDocument(
        report,
        documentStorage: ReportDocumentStorage(
          supportDirectoryProvider: () async => support,
        ),
      );
      expect(loaded, bytes);
    },
  );

  testWidgets('historical PDF details show an in-app PDF preview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: ReportDocumentScreen(
          report: DemoReportSeeder.historicalReports.first,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(PdfPreview), findsOneWidget);
    expect(find.text('The original report could not be opened.'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
