import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prenest/core/data/session_database_service.dart';
import 'package:prenest/core/di.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/records/records_provider.dart';
import 'package:prenest/features/summary/clinical_summary_builder.dart';
import 'package:prenest/features/summary/doctor_summary_pdf_service.dart';
import 'package:prenest/features/summary/doctor_summary_provider.dart';
import 'package:prenest/features/trends/reference_range.dart';

void main() {
  group('Doctor summary PDF', () {
    test(
      'sanitizes rendered text and keeps sections numbered in order',
      () async {
        const service = DoctorSummaryPdfService();
        final data = _sampleSummary();

        final text = service.buildPlainTextSummary(data);
        expect(text.codeUnits.every((codeUnit) => codeUnit <= 0x7f), isTrue);
        expect(text, contains('Stage / Mode: Planning - baseline - okay'));
        expect(text, contains('5. QUESTIONS TO ASK YOUR DOCTOR:'));
        expect(text, isNot(contains('4. UNCERTAIN')));
        expect(text, isNot(contains('Age: 0')));
        expect(text, isNot(contains('Blood Group:')));
        expect(text, isNot(contains('∅')));
        expect(text, isNot(contains('☑')));
        expect(text, isNot(contains(r'0\mathbb{d}')));
        expect(text, contains('Check 0, [x] and none values'));
        expect(
          '1. MEASURED'.allMatches(text).first.start,
          lessThan('2. CYCLE'.allMatches(text).first.start),
        );
        expect(
          '2. CYCLE'.allMatches(text).first.start,
          lessThan('3. APP'.allMatches(text).first.start),
        );
        expect(
          '3. APP'.allMatches(text).first.start,
          lessThan('5. QUESTIONS'.allMatches(text).first.start),
        );
        expect('SYNTHETIC DEMO DATA'.allMatches(text), hasLength(1));

        final pdf = await service.buildOnePagePdf(data);
        expect(pdf, isNotEmpty);
      },
    );

    test('does not reassure when a verified lab is outside its range', () {
      final container = ProviderContainer(
        overrides: [
          databaseServiceProvider.overrideWithValue(SessionDatabaseService()),
          initialVerifiedResultsProvider.overrideWithValue([
            VerifiedResult(
              id: 'amh-out-of-range',
              personId: 'primary_user',
              testNameStd: 'AMH',
              value: 5.3,
              unit: 'ng/mL',
              date: DateTime(2026, 6, 1),
              stage: 'planning',
              status: VerificationStatus.confirmed,
            ),
          ]),
        ],
      );
      addTearDown(container.dispose);

      final summary = container.read(doctorSummaryProvider);
      final amh = summary.measuredLabs.firstWhere(
        (lab) => lab.testName == 'AMH',
      );
      expect(amh.isFlagged, isTrue);
      expect(
        summary.appObservations.any(
          (item) => item.detail.contains(
            'Logged parameters appear consistent with standard printed reference ranges.',
          ),
        ),
        isFalse,
      );
    });

    test('does not apply a male reference range to Serum Testosterone', () {
      final range = kStandardLabRanges['Serum Testosterone']!;

      expect(range, contains('Lab-dependent'));
      expect(ReferenceRange.parse(range), isNull);
    });
  });
}

DoctorSummaryData _sampleSummary() {
  return DoctorSummaryData(
    partnerName: 'Nikki',
    partnerRole: 'Patient',
    partnerAge: 0,
    bloodGroup: '',
    stageDisplayName: 'Planning',
    stageDescription: 'baseline – okay',
    generatedAt: DateTime(2026, 6, 1),
    measuredLabs: const [
      LabFactItem(
        testName: 'TSH',
        valueWithUnit: '2.7 µIU/mL',
        dateStr: '1 Jun 2026',
        referenceRange: '0.4 – 4.0 mIU/L',
        statusLabel: 'Confirmed',
        isSyntheticDemo: true,
      ),
    ],
    measuredVitals: const [],
    cycleSummary: const CycleSummaryData(
      irregularCycleMode: false,
      averageCycleLength: 28,
      currentCycleDay: 4,
      lastPeriodDateStr: '28 May 2026',
      flowIntensity: 'Light',
      activeSymptoms: [],
      flaggedPcosCount: 0,
      totalPcosCount: 5,
      flaggedPcosNames: [],
      patternSummary: 'No unusual pattern noted',
    ),
    appObservations: const [
      AppObservationItem(
        category: 'Test',
        title: 'Review ∅ and ☑',
        detail: 'Keep µIU/mL and → text readable',
      ),
    ],
    uncertainItems: const [],
    clinicalSummary: const ClinicalSummary(
      totalLoggedDays: 0,
      goodDays: 0,
      mediumDays: 0,
      worseDays: 0,
      topSymptoms: [],
      worseOrRedFlagDates: [],
      labDeltas: [],
      outOfRangeMarkers: [],
      doctorQuestions: [],
    ),
    clinicalSummaryLoading: false,
    clinicalSummaryError: null,
    autoQuestions: const [r'Check 0\mathbb{d}, ☑ and ∅ values'],
    customQuestions: const [],
  );
}
