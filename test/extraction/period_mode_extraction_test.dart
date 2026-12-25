import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/core/di.dart';
import 'package:prenest/core/models/medical_report.dart';
import 'package:prenest/core/models/report_test_result.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/onboarding/mode_selection_state.dart';
import 'package:prenest/features/profile/profile_provider.dart';
import 'package:prenest/features/reports/extraction/normaliser.dart';
import 'package:prenest/features/reports/extraction/parser.dart';
import 'package:prenest/features/trends/trend_models.dart';

void main() {
  final sampleReportTexts = <String, ({DateTime date, String text, Map<String, ({double value, String unit, String range})> expected})>{
    'report1_jan.pdf': (
      date: DateTime.utc(2026, 1, 10),
      text: '''
SAMPLE DIAGNOSTICS - DEMO DATA, NOT A REAL REPORT
Patient: Demo User (fictional)
Report Date: 10/01/2026
Cycle Day: 3
Test Name
Result
Unit
Reference Range
Hemoglobin
10.8
g/dL
12.0 - 15.0
Fasting Blood Sugar
112
mg/dL
70 - 99
HbA1c
5.9
%
4.0 - 5.6
Fasting Insulin
28.4
uIU/mL
2.6 - 24.9
TSH
4.8
uIU/mL
0.4 - 4.0
LH
14.2
mIU/mL
2.4 - 12.6
FSH
5.1
mIU/mL
3.5 - 12.5
Prolactin
26.1
ng/mL
4.8 - 23.3
AMH
7.8
ng/mL
1.0 - 4.0
Serum Testosterone
68
ng/dL
8 - 48
''',
      expected: {
        'Hemoglobin': (value: 10.8, unit: 'g/dL', range: '12.0 - 15.0'),
        'Fasting Blood Sugar': (value: 112, unit: 'mg/dL', range: '70 - 99'),
        'HbA1c': (value: 5.9, unit: '%', range: '4.0 - 5.6'),
        'Fasting Insulin': (value: 28.4, unit: 'uIU/mL', range: '2.6 - 24.9'),
        'TSH': (value: 4.8, unit: 'uIU/mL', range: '0.4 - 4.0'),
        'LH': (value: 14.2, unit: 'mIU/mL', range: '2.4 - 12.6'),
        'FSH': (value: 5.1, unit: 'mIU/mL', range: '3.5 - 12.5'),
        'Prolactin': (value: 26.1, unit: 'ng/mL', range: '4.8 - 23.3'),
        'AMH': (value: 7.8, unit: 'ng/mL', range: '1.0 - 4.0'),
        'Serum Testosterone': (value: 68, unit: 'ng/dL', range: '8 - 48'),
      },
    ),
    'report2_apr.pdf': (
      date: DateTime.utc(2026, 4, 11),
      text: '''
SAMPLE DIAGNOSTICS - DEMO DATA, NOT A REAL REPORT
Patient: Demo User (fictional)
Report Date: 11/04/2026
Cycle Day: 3
Test Name
Result
Unit
Reference Range
Hemoglobin
11.3
g/dL
12.0 - 15.0
Fasting Blood Sugar
106
mg/dL
70 - 99
HbA1c
5.8
%
4.0 - 5.6
Fasting Insulin
24.1
uIU/mL
2.6 - 24.9
TSH
4.1
uIU/mL
0.4 - 4.0
LH
12.9
mIU/mL
2.4 - 12.6
FSH
5.3
mIU/mL
3.5 - 12.5
Prolactin
23.9
ng/mL
4.8 - 23.3
AMH
7.1
ng/mL
1.0 - 4.0
Serum Testosterone
59
ng/dL
8 - 48
''',
      expected: {
        'Hemoglobin': (value: 11.3, unit: 'g/dL', range: '12.0 - 15.0'),
        'Fasting Blood Sugar': (value: 106, unit: 'mg/dL', range: '70 - 99'),
        'HbA1c': (value: 5.8, unit: '%', range: '4.0 - 5.6'),
        'Fasting Insulin': (value: 24.1, unit: 'uIU/mL', range: '2.6 - 24.9'),
        'TSH': (value: 4.1, unit: 'uIU/mL', range: '0.4 - 4.0'),
        'LH': (value: 12.9, unit: 'mIU/mL', range: '2.4 - 12.6'),
        'FSH': (value: 5.3, unit: 'mIU/mL', range: '3.5 - 12.5'),
        'Prolactin': (value: 23.9, unit: 'ng/mL', range: '4.8 - 23.3'),
        'AMH': (value: 7.1, unit: 'ng/mL', range: '1.0 - 4.0'),
        'Serum Testosterone': (value: 59, unit: 'ng/dL', range: '8 - 48'),
      },
    ),
    'report3_jul.pdf': (
      date: DateTime.utc(2026, 7, 12),
      text: '''
SAMPLE DIAGNOSTICS - DEMO DATA, NOT A REAL REPORT
Patient: Demo User (fictional)
Report Date: 12/07/2026
Cycle Day: 3
Test Name
Result
Unit
Reference Range
Hemoglobin
11.9
g/dL
12.0 - 15.0
Fasting Blood Sugar
101
mg/dL
70 - 99
HbA1c
5.7
%
4.0 - 5.6
Fasting Insulin
20.3
uIU/mL
2.6 - 24.9
TSH
3.6
uIU/mL
0.4 - 4.0
LH
11.4
mIU/mL
2.4 - 12.6
FSH
5.6
mIU/mL
3.5 - 12.5
Prolactin
21.0
ng/mL
4.8 - 23.3
AMH
6.4
ng/mL
1.0 - 4.0
Serum Testosterone
52
ng/dL
8 - 48
''',
      expected: {
        'Hemoglobin': (value: 11.9, unit: 'g/dL', range: '12.0 - 15.0'),
        'Fasting Blood Sugar': (value: 101, unit: 'mg/dL', range: '70 - 99'),
        'HbA1c': (value: 5.7, unit: '%', range: '4.0 - 5.6'),
        'Fasting Insulin': (value: 20.3, unit: 'uIU/mL', range: '2.6 - 24.9'),
        'TSH': (value: 3.6, unit: 'uIU/mL', range: '0.4 - 4.0'),
        'LH': (value: 11.4, unit: 'mIU/mL', range: '2.4 - 12.6'),
        'FSH': (value: 5.6, unit: 'mIU/mL', range: '3.5 - 12.5'),
        'Prolactin': (value: 21.0, unit: 'ng/mL', range: '4.8 - 23.3'),
        'AMH': (value: 6.4, unit: 'ng/mL', range: '1.0 - 4.0'),
        'Serum Testosterone': (value: 52, unit: 'ng/dL', range: '8 - 48'),
      },
    ),
    'report4_oct.pdf': (
      date: DateTime.utc(2026, 10, 10),
      text: '''
SAMPLE DIAGNOSTICS - DEMO DATA, NOT A REAL REPORT
Patient: Demo User (fictional)
Report Date: 10/10/2026
Cycle Day: 3
Test Name
Result
Unit
Reference Range
Hemoglobin
12.2
g/dL
12.0 - 15.0
Fasting Blood Sugar
96
mg/dL
70 - 99
HbA1c
5.5
%
4.0 - 5.6
Fasting Insulin
17.8
uIU/mL
2.6 - 24.9
TSH
3.1
uIU/mL
0.4 - 4.0
LH
10.2
mIU/mL
2.4 - 12.6
FSH
5.8
mIU/mL
3.5 - 12.5
Prolactin
19.4
ng/mL
4.8 - 23.3
AMH
5.9
ng/mL
1.0 - 4.0
Serum Testosterone
47
ng/dL
8 - 48
''',
      expected: {
        'Hemoglobin': (value: 12.2, unit: 'g/dL', range: '12.0 - 15.0'),
        'Fasting Blood Sugar': (value: 96, unit: 'mg/dL', range: '70 - 99'),
        'HbA1c': (value: 5.5, unit: '%', range: '4.0 - 5.6'),
        'Fasting Insulin': (value: 17.8, unit: 'uIU/mL', range: '2.6 - 24.9'),
        'TSH': (value: 3.1, unit: 'uIU/mL', range: '0.4 - 4.0'),
        'LH': (value: 10.2, unit: 'mIU/mL', range: '2.4 - 12.6'),
        'FSH': (value: 5.8, unit: 'mIU/mL', range: '3.5 - 12.5'),
        'Prolactin': (value: 19.4, unit: 'ng/mL', range: '4.8 - 23.3'),
        'AMH': (value: 5.9, unit: 'ng/mL', range: '1.0 - 4.0'),
        'Serum Testosterone': (value: 47, unit: 'ng/dL', range: '8 - 48'),
      },
    ),
    'demo_scan_dec.pdf': (
      date: DateTime.utc(2026, 12, 20),
      text: '''
SAMPLE DIAGNOSTICS - DEMO DATA, NOT A REAL REPORT
Patient: Demo User (fictional)
Report Date: 20/12/2026
Cycle Day: 3
Test Name
Result
Unit
Reference Range
Hemoglobin
12.6
g/dL
12.0 - 15.0
Fasting Blood Sugar
92
mg/dL
70 - 99
HbA1c
5.4
%
4.0 - 5.6
Fasting Insulin
14.6
uIU/mL
2.6 - 24.9
TSH
2.7
uIU/mL
0.4 - 4.0
LH
9.1
mIU/mL
2.4 - 12.6
FSH
6.0
mIU/mL
3.5 - 12.5
Prolactin
17.2
ng/mL
4.8 - 23.3
AMH
5.3
ng/mL
1.0 - 4.0
Serum Testosterone
41
ng/dL
8 - 48
''',
      expected: {
        'Hemoglobin': (value: 12.6, unit: 'g/dL', range: '12.0 - 15.0'),
        'Fasting Blood Sugar': (value: 92, unit: 'mg/dL', range: '70 - 99'),
        'HbA1c': (value: 5.4, unit: '%', range: '4.0 - 5.6'),
        'Fasting Insulin': (value: 14.6, unit: 'uIU/mL', range: '2.6 - 24.9'),
        'TSH': (value: 2.7, unit: 'uIU/mL', range: '0.4 - 4.0'),
        'LH': (value: 9.1, unit: 'mIU/mL', range: '2.4 - 12.6'),
        'FSH': (value: 6.0, unit: 'mIU/mL', range: '3.5 - 12.5'),
        'Prolactin': (value: 17.2, unit: 'ng/mL', range: '4.8 - 23.3'),
        'AMH': (value: 5.3, unit: 'ng/mL', range: '1.0 - 4.0'),
        'Serum Testosterone': (value: 41, unit: 'ng/dL', range: '8 - 48'),
      },
    ),
  };

  group('periodTracker mode extraction and trends', () {
    test('mock extraction is disabled by default', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(useMockExtractionProvider), isFalse);
    });

    test('reportParserProvider restricts to 10 period terms only in periodTracker mode', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(reportParserProvider).restrictToDictionary, isFalse);

      container
          .read(modeSelectionProvider.notifier)
          .selectMode(PreNestMode.periodTracker);

      final periodParser = container.read(reportParserProvider);
      expect(periodParser.restrictToDictionary, isTrue);
      expect(periodParser.normaliser.dictionary, hasLength(10));

      final extracted = periodParser.parsePlainText('''
Report Date: 10/01/2026
Hemoglobin 12.1 g/dL 12.0 - 15.0
Platelet Count 250 ×10³/µL 150 - 450
Unknown Custom Marker 42 mg/dL 10 - 50
Fasting Insulin 18.2 uIU/mL 2.6 - 24.9
''');
      expect(
        extracted.map((e) => e.testNameStd).toList(),
        ['Hemoglobin', 'Fasting Insulin'],
      );
    });

    test('extracts every value, unit, date, and reference range from all 5 sample PDFs', () {
      final parser = ReportParser(
        normaliser: LabNormaliser.forPeriodMode(),
        restrictToDictionary: true,
      );

      for (final entry in sampleReportTexts.entries) {
        final fields = parser.parsePlainText(entry.value.text);
        expect(
          fields.length,
          entry.value.expected.length,
          reason: '${entry.key} should extract all 10 period-mode fields',
        );

        final byName = {for (final f in fields) f.testNameStd: f};
        for (final exp in entry.value.expected.entries) {
          final field = byName[exp.key];
          expect(field, isNotNull, reason: '${entry.key} missing ${exp.key}');
          expect(field!.value, exp.value.value, reason: '${entry.key} ${exp.key} value');
          expect(field.unit, exp.value.unit, reason: '${entry.key} ${exp.key} unit');
          expect(field.printedRange, exp.value.range, reason: '${entry.key} ${exp.key} range');
          expect(field.date, entry.value.date, reason: '${entry.key} ${exp.key} date');
        }
      }
    });

    test('builds ordered trend points and differences for all 10 period-mode parameters', () {
      final parser = ReportParser(
        normaliser: LabNormaliser.forPeriodMode(),
        restrictToDictionary: true,
      );
      final her = const PartnerProfile(
        id: 'her',
        name: 'Nikk',
        role: 'Her',
        initials: 'NK',
      );
      final params = trendParametersFor(her, periodMode: true);
      expect(params, hasLength(10));

      final reports = <MedicalReport>[];
      var i = 0;
      for (final entry in sampleReportTexts.entries) {
        final fields = parser.parsePlainText(entry.value.text);
        reports.add(
          MedicalReport(
            id: 'r_${++i}',
            personId: her.id,
            reportDate: entry.value.date,
            stage: 'trying',
            trimester: null,
            pregnancyWeek: null,
            sourceName: entry.key,
            provenance: RecordProvenance.userVerified,
            results: [
              for (final f in fields)
                ReportTestResult(
                  id: 'res_${i}_${f.id}',
                  testNameStd: f.testNameStd ?? f.testNameRaw,
                  value: f.value!,
                  unit: f.unit ?? '',
                  status: VerificationStatus.confirmed,
                  provenance: RecordProvenance.userVerified,
                ),
            ],
          ),
        );
      }

      // Shuffle to prove buildTrendPoints orders ascending by reportDate.
      final reversed = reports.reversed.toList();
      for (final param in params) {
        final points = buildTrendPoints(
          reports: reversed,
          personId: her.id,
          parameter: param,
        );
        final summary = summarizeTrend(points);
        expect(summary.count, 5, reason: '${param.testName} should have 5 points');
        expect(param.referenceRange, isNotNull, reason: '${param.testName} needs reference range');
        expect(points.first.date, DateTime.utc(2026, 1, 10));
        expect(points.last.date, DateTime.utc(2026, 12, 20));
        expect(summary.difference, isNotNull);
      }
    });
  });
}
