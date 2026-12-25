import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/core/models/medical_report.dart';
import 'package:prenest/core/models/report_test_result.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/reports/extraction/embedded_pdf_text_extractor.dart';
import 'package:prenest/features/reports/extraction/mlkit_extractor.dart';
import 'package:prenest/features/reports/extraction/parser.dart';
import 'package:prenest/features/verify/scan_confidence_gate.dart';

void main() {
  const expectedReports = <String, Map<String, (double, String)>>{
    'report1_jan.pdf': {
      'Hemoglobin': (10.8, 'g/dL'),
      'Fasting Blood Sugar': (112, 'mg/dL'),
      'HbA1c': (5.9, '%'),
      'Fasting Insulin': (28.4, 'uIU/mL'),
      'TSH': (4.8, 'uIU/mL'),
      'LH': (14.2, 'mIU/mL'),
      'FSH': (5.1, 'mIU/mL'),
      'Prolactin': (26.1, 'ng/mL'),
      'AMH': (7.8, 'ng/mL'),
      'Serum Testosterone': (68, 'ng/dL'),
    },
    'report2_apr.pdf': {
      'Hemoglobin': (11.3, 'g/dL'),
      'Fasting Blood Sugar': (106, 'mg/dL'),
      'HbA1c': (5.8, '%'),
      'Fasting Insulin': (24.1, 'uIU/mL'),
      'TSH': (4.1, 'uIU/mL'),
      'LH': (12.9, 'mIU/mL'),
      'FSH': (5.3, 'mIU/mL'),
      'Prolactin': (23.9, 'ng/mL'),
      'AMH': (7.1, 'ng/mL'),
      'Serum Testosterone': (59, 'ng/dL'),
    },
    'report3_jul.pdf': {
      'Hemoglobin': (11.9, 'g/dL'),
      'Fasting Blood Sugar': (101, 'mg/dL'),
      'HbA1c': (5.7, '%'),
      'Fasting Insulin': (20.3, 'uIU/mL'),
      'TSH': (3.6, 'uIU/mL'),
      'LH': (11.4, 'mIU/mL'),
      'FSH': (5.6, 'mIU/mL'),
      'Prolactin': (21.0, 'ng/mL'),
      'AMH': (6.4, 'ng/mL'),
      'Serum Testosterone': (52, 'ng/dL'),
    },
    'report4_oct.pdf': {
      'Hemoglobin': (12.2, 'g/dL'),
      'Fasting Blood Sugar': (96, 'mg/dL'),
      'HbA1c': (5.5, '%'),
      'Fasting Insulin': (17.8, 'uIU/mL'),
      'TSH': (3.1, 'uIU/mL'),
      'LH': (10.2, 'mIU/mL'),
      'FSH': (5.8, 'mIU/mL'),
      'Prolactin': (19.4, 'ng/mL'),
      'AMH': (5.9, 'ng/mL'),
      'Serum Testosterone': (47, 'ng/dL'),
    },
    'demo_scan_dec.pdf': {
      'Hemoglobin': (12.6, 'g/dL'),
      'Fasting Blood Sugar': (92, 'mg/dL'),
      'HbA1c': (5.4, '%'),
      'Fasting Insulin': (14.6, 'uIU/mL'),
      'TSH': (2.7, 'uIU/mL'),
      'LH': (9.1, 'mIU/mL'),
      'FSH': (6.0, 'mIU/mL'),
      'Prolactin': (17.2, 'ng/mL'),
      'AMH': (5.3, 'ng/mL'),
      'Serum Testosterone': (41, 'ng/dL'),
    },
  };

  test('extracts and gates all five digital lab PDFs as readable text', () async {
    const pdfTextExtractor = EmbeddedPdfTextExtractor();
    const parser = ReportParser();
    final priorReports = <MedicalReport>[];

    for (final report in expectedReports.entries) {
      final file = File('assets/demo_reports/${report.key}');
      final text = await pdfTextExtractor.extract(
        Uint8List.fromList(await file.readAsBytes()),
      );
      expect(text, isNotEmpty, reason: report.key);

      final fields = parser.parsePlainText(text, sourceConfidence: 0.95);
      final fieldsByName = {
        for (final field in fields) field.testNameStd: field,
      };
      expect(
        fieldsByName.keys.toSet(),
        report.value.keys.toSet(),
        reason: '${report.key}\n$text',
      );

      for (final expected in report.value.entries) {
        final field = fieldsByName[expected.key]!;
        expect(field.value, expected.value.$1, reason: report.key);
        expect(field.unit, expected.value.$2, reason: report.key);
        expect(
          field.confidence,
          greaterThanOrEqualTo(0.85),
          reason: report.key,
        );

        final assessment = assessScanField(
          field: field,
          testName: field.testNameStd ?? field.testNameRaw,
          value: field.value,
          unit: field.unit ?? '',
          priorReports: priorReports,
        );
        debugPrint(
          '[${report.key}] raw_label=${field.testNameRaw} '
          'parsed_value=${field.value} unit=${field.unit} '
          'confidence=${field.confidence} gate_status=${assessment.tier.name}',
        );
        expect(assessment.tier, ScanFieldTier.green, reason: report.key);
      }

      final reportDate = fields.first.date!;
      priorReports.add(
        MedicalReport(
          id: report.key,
          personId: 'demo',
          reportDate: reportDate,
          stage: null,
          trimester: null,
          pregnancyWeek: null,
          sourceName: report.key,
          provenance: RecordProvenance.userVerified,
          results: fields
              .where((field) => field.value != null && field.unit != null)
              .map(
                (field) => ReportTestResult(
                  id: field.id,
                  testNameStd: field.testNameStd ?? field.testNameRaw,
                  value: field.value!,
                  unit: field.unit!,
                  status: VerificationStatus.confirmed,
                  provenance: RecordProvenance.userVerified,
                ),
              )
              .toList(growable: false),
        ),
      );
    }
  });

  test('extracts ten fields and flags only converted AMH yellow', () async {
    const pdfTextExtractor = EmbeddedPdfTextExtractor();
    const parser = ReportParser();
    final priorBytes = Uint8List.fromList(
      await File('assets/demo_reports/demo_scan_dec.pdf').readAsBytes(),
    );
    final priorFields = parser.parsePlainText(
      await pdfTextExtractor.extract(priorBytes),
      sourceConfidence: 0.95,
    );
    final priorReport = MedicalReport(
      id: 'demo_scan_dec',
      personId: 'demo',
      reportDate: priorFields.first.date!,
      stage: null,
      trimester: null,
      pregnancyWeek: null,
      sourceName: 'demo_scan_dec.pdf',
      provenance: RecordProvenance.userVerified,
      results: priorFields
          .where((field) => field.value != null && field.unit != null)
          .map(
            (field) => ReportTestResult(
              id: field.id,
              testNameStd: field.testNameStd ?? field.testNameRaw,
              value: field.value!,
              unit: field.unit!,
              status: VerificationStatus.confirmed,
              provenance: RecordProvenance.userVerified,
            ),
          )
          .toList(growable: false),
    );
    final testFile = File('assets/demo_reports/demo_scan_yellow_test.pdf');
    final fields = parser.parsePlainText(
      await pdfTextExtractor.extract(
        Uint8List.fromList(await testFile.readAsBytes()),
      ),
      sourceConfidence: 0.95,
    );
    final fieldsByName = {for (final field in fields) field.testNameStd: field};

    expect(fieldsByName.keys.toSet(), {
      'Hemoglobin',
      'Fasting Blood Sugar',
      'HbA1c',
      'Fasting Insulin',
      'TSH',
      'LH',
      'FSH',
      'Prolactin',
      'AMH',
      'Serum Testosterone',
    });
    expect(fields, hasLength(10));

    final statuses = <String, ScanFieldTier>{};
    for (final field in fields) {
      final assessment = assessScanField(
        field: field,
        testName: field.testNameStd ?? field.testNameRaw,
        value: field.value,
        unit: field.unit ?? '',
        priorReports: [priorReport],
      );
      statuses[field.testNameStd!] = assessment.tier;
      debugPrint(
        '[demo_scan_yellow_test.pdf] raw_label=${field.testNameRaw} '
        'parsed_value=${field.value} unit=${field.unit} '
        'confidence=${field.confidence} gate_status=${assessment.tier.name} '
        'reason=${assessment.reason}',
      );

      if (field.testNameStd == 'AMH') {
        expect(field.value, 20.0);
        expect(field.unit, 'pmol/L');
        expect(field.confidence, greaterThanOrEqualTo(0.85));
        expect(assessment.tier, ScanFieldTier.yellow);
        expect(assessment.reason, ScanFlagReason.unitMismatch);
        expect(assessment.normalizedUnit, 'ng/mL');
        expect(assessment.normalizedValue, closeTo(2.8, 0.02));
      } else {
        expect(assessment.tier, ScanFieldTier.green, reason: field.testNameStd);
      }
    }

    expect(
      statuses.entries
          .where((entry) => entry.value == ScanFieldTier.yellow)
          .map((entry) => entry.key),
      ['AMH'],
    );
    expect(
      statuses.values.where((tier) => tier == ScanFieldTier.gray),
      isEmpty,
    );
  });

  test(
    'extraction service parses embedded-text files without raster OCR',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'embedded_pdf_text_test_',
      );
      try {
        final textFile = File('${directory.path}\\embedded-report-text.txt');
        await textFile.writeAsString(
          'Report date 2026-12-20\nHemoglobin 12.6 g/dL',
        );

        final fields = await const MlKitExtractionService().extract(textFile);

        expect(fields, hasLength(1));
        expect(fields.single.testNameStd, 'Hemoglobin');
        expect(fields.single.value, 12.6);
        expect(fields.single.confidence, greaterThanOrEqualTo(0.85));
      } finally {
        await directory.delete(recursive: true);
      }
    },
  );
}
