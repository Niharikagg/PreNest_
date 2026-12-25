import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/core/models/extracted_field.dart';
import 'package:prenest/core/models/medical_report.dart';
import 'package:prenest/core/models/report_test_result.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/verify/lab_scan_questions.dart';
import 'package:prenest/features/verify/scan_confidence_gate.dart';

void main() {
  final priorReport = _report(
    date: DateTime.utc(2026, 1, 1),
    results: [
      _result('HbA1c', 5.8, '%'),
      _result('Fasting Blood Sugar', 100, 'mg/dL'),
    ],
  );

  test('high-confidence plausible value with matching units auto-verifies', () {
    final assessment = assessScanField(
      field: _field(confidence: 0.95),
      testName: 'Hemoglobin',
      value: 13.2,
      unit: 'g/dL',
      priorReports: const [],
    );

    expect(assessment.tier, ScanFieldTier.green);
    expect(assessment.reason, isNull);
  });

  test('the supported scan panel defines all ten canonical trend units', () {
    expect(kScanTrendUnits.keys.toSet(), {
      'amh',
      'fasting blood sugar',
      'fasting insulin',
      'fsh',
      'hba1c',
      'hemoglobin',
      'lh',
      'prolactin',
      'serum testosterone',
      'tsh',
    });
    for (final name in kScanTrendUnits.keys) {
      expect(labDefinitionFor(name), isNotNull, reason: name);
    }
  });

  test('ASCII lookalike insulin units normalize without a mismatch flag', () {
    final assessment = assessScanField(
      field: _field(
        testName: 'Fasting Insulin',
        value: 14.6,
        unit: 'ulU/mL',
        confidence: 0.99,
      ),
      testName: 'Fasting Insulin',
      value: 14.6,
      unit: 'ulU/mL',
      priorReports: [
        _report(
          date: DateTime.utc(2026, 12, 1),
          results: [_result('Fasting Insulin', 17.8, 'uIU/mL')],
        ),
      ],
    );

    expect(assessment.tier, ScanFieldTier.green);
    expect(assessment.reason, isNull);
  });

  test('LH and FSH milli-unit lookalikes normalize; true unit changes flag', () {
    for (final testName in ['LH', 'FSH']) {
      final normalized = assessScanField(
        field: _field(testName: testName, value: 9.1, unit: 'mlU/mL'),
        testName: testName,
        value: 9.1,
        unit: 'mlU/mL',
        priorReports: [
          _report(
            date: DateTime.utc(2026, 12, 1),
            results: [_result(testName, 8.7, 'mIU/mL')],
          ),
        ],
      );
      final actualUnitChange = assessScanField(
        field: _field(testName: testName, value: 9.1, unit: 'uIU/mL'),
        testName: testName,
        value: 9.1,
        unit: 'uIU/mL',
        priorReports: [
          _report(
            date: DateTime.utc(2026, 12, 1),
            results: [_result(testName, 8.7, 'mIU/mL')],
          ),
        ],
      );

      debugPrint(
        '$testName raw=mlU/mL canonical=${normalized.normalizedUnit ?? 'mIU/mL'} '
        'confidence=0.95 gate=${normalized.tier.name} reason=${normalized.reason}',
      );
      debugPrint(
        '$testName raw=uIU/mL canonical=uIU/mL confidence=0.95 '
        'gate=${actualUnitChange.tier.name} reason=${actualUnitChange.reason}',
      );
      expect(normalized.tier, ScanFieldTier.green);
      expect(normalized.reason, isNull);
      expect(actualUnitChange.tier, ScanFieldTier.yellow);
      expect(actualUnitChange.reason, ScanFlagReason.unitMismatch);
    }
  });

  test(
    'low confidence, convertible units, and decimal outliers are yellow',
    () {
      final lowConfidence = assessScanField(
        field: _field(confidence: 0.84),
        testName: 'Hemoglobin',
        value: 13.2,
        unit: 'g/dL',
        priorReports: const [],
      );
      expect(lowConfidence.reason, ScanFlagReason.lowConfidence);

      final convertibleUnit = assessScanField(
        field: _field(testName: 'Fasting Blood Sugar', confidence: 0.99),
        testName: 'Fasting Blood Sugar',
        value: 5.55,
        unit: 'mmol/L',
        priorReports: [priorReport],
      );
      expect(convertibleUnit.tier, ScanFieldTier.yellow);
      expect(convertibleUnit.reason, ScanFlagReason.unitMismatch);
      expect(convertibleUnit.normalizedUnit, 'mg/dL');
      expect(convertibleUnit.normalizedValue, closeTo(100, 1));

      final decimalOutlier = assessScanField(
        field: _field(testName: 'HbA1c', confidence: 0.99),
        testName: 'HbA1c',
        value: 58,
        unit: '%',
        priorReports: [priorReport],
      );
      expect(decimalOutlier.tier, ScanFieldTier.yellow);
      expect(decimalOutlier.reason, ScanFlagReason.checkDecimal);
    },
  );

  test('missing values are gray and omitted from trend questions', () {
    final assessment = assessScanField(
      field: _field(value: null, unit: null),
      testName: 'Hemoglobin',
      value: null,
      unit: '',
      priorReports: const [],
    );
    expect(assessment.tier, ScanFieldTier.gray);

    final questions = buildLabScanQuestions(
      results: [_result('Fasting Blood Sugar', 120, 'mg/dL')],
      priorReports: [priorReport],
    );
    expect(questions, hasLength(1));
    expect(questions.single.tag, kLabScanQuestionTag);
    expect(
      questions.single.text,
      contains('changed from 100 mg/dL to 120 mg/dL'),
    );
  });
}

ExtractedField _field({
  String testName = 'Hemoglobin',
  double? value = 13.2,
  String? unit = 'g/dL',
  double confidence = 0.95,
}) {
  return ExtractedField(
    id: 'scan_field',
    testNameRaw: testName,
    testNameStd: testName,
    value: value,
    unit: unit,
    date: DateTime.utc(2026, 2, 1),
    printedRange: null,
    confidence: confidence,
    status: ExtractionStatus.auto,
    bbox: null,
  );
}

MedicalReport _report({
  required DateTime date,
  required List<ReportTestResult> results,
}) {
  return MedicalReport(
    id: 'prior',
    personId: 'partner',
    reportDate: date,
    stage: null,
    trimester: null,
    pregnancyWeek: null,
    sourceName: null,
    provenance: RecordProvenance.userVerified,
    results: results,
  );
}

ReportTestResult _result(String name, double value, String unit) {
  return ReportTestResult(
    id: name,
    testNameStd: name,
    value: value,
    unit: unit,
    status: VerificationStatus.confirmed,
    provenance: RecordProvenance.userVerified,
  );
}
