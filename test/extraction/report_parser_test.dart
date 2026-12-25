import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/features/reports/extraction/parser.dart';

void main() {
  final parser = const ReportParser();
  late Map<String, String> fixtureText;

  setUpAll(() {
    final fixture = jsonDecode(
      File('test/fixtures/synthetic_report_text.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    fixtureText = (fixture['reports'] as Map<String, dynamic>).map(
      (name, text) => MapEntry(name, text as String),
    );
  });

  test('extracts strict ISO report dates from the supplied PDF text', () {
    final fields = parser.parsePlainText(
      'Report date\n2026-11-13\nSemen volume\n2.4\nmL',
    );

    expect(fields, hasLength(1));
    expect(fields.single.date, DateTime.utc(2026, 11, 13));
  });

  test('missing and invalid report dates remain unset', () {
    final missing = parser.parsePlainText('Semen volume 2.4 mL');
    final invalid = parser.parsePlainText(
      'Report date\n2026-02-30\nSemen volume 2.4 mL',
    );

    expect(missing.single.date, isNull);
    expect(invalid.single.date, isNull);
    expect(missing.single.status.name, 'needsReview');
  });

  test('preserves the printed date from all ten supplied report fixtures', () {
    const expectedDates = {
      'Male_Semen_Analysis_01.pdf': '2026-11-13',
      'Male_Semen_Analysis_02.pdf': '2026-11-20',
      'Male_Semen_Analysis_03.pdf': '2026-11-27',
      'Male_Semen_Analysis_04.pdf': '2026-12-04',
      'Male_Semen_Analysis_05_NEW.pdf': '2026-12-11',
      'Female_Antenatal_01_CBC.pdf': '2026-09-03',
      'Female_Antenatal_02_HB.pdf': '2026-09-24',
      'Female_Antenatal_03_CBC.pdf': '2026-10-15',
      'Female_Antenatal_04_CBC.pdf': '2026-11-05',
      'Female_Antenatal_05_NEW_CBC.pdf': '2026-12-11',
    };

    for (final entry in expectedDates.entries) {
      final fields = parser.parsePlainText(fixtureText[entry.key]!);
      expect(fields, isNotEmpty, reason: entry.key);
      expect(
        fields.first.date?.toIso8601String(),
        '${entry.value}T00:00:00.000Z',
        reason: entry.key,
      );
    }
  });

  test(
    'extracts all distinct male parameters and decimals from supplied PDFs',
    () {
      const expected = {
        'Male_Semen_Analysis_01.pdf': {
          'Semen Volume': 2.4,
          'Sperm Concentration': 42.0,
          'Progressive Motility': 48.0,
          'Total Motility': 62.0,
        },
        'Male_Semen_Analysis_02.pdf': {
          'Semen Volume': 2.1,
          'Sperm Concentration': 38.0,
          'Progressive Motility': 45.0,
          'Total Motility': 60.0,
        },
        'Male_Semen_Analysis_03.pdf': {
          'Semen Volume': 2.7,
          'Sperm Concentration': 46.0,
          'Progressive Motility': 52.0,
          'Total Motility': 66.0,
        },
        'Male_Semen_Analysis_04.pdf': {
          'Semen Volume': 2.3,
          'Sperm Concentration': 40.0,
          'Progressive Motility': 47.0,
          'Total Motility': 61.0,
        },
        'Male_Semen_Analysis_05_NEW.pdf': {
          'Semen Volume': 2.5,
          'Sperm Concentration': 44.0,
          'Progressive Motility': 50.0,
          'Total Motility': 64.0,
        },
      };

      for (final entry in expected.entries) {
        final fields = parser.parsePlainText(fixtureText[entry.key]!);
        final byName = {for (final field in fields) field.testNameStd: field};
        expect(
          byName.keys.toSet(),
          entry.value.keys.toSet(),
          reason: entry.key,
        );
        for (final expectedField in entry.value.entries) {
          expect(
            byName[expectedField.key]!.value,
            expectedField.value,
            reason: '${entry.key}: ${expectedField.key}',
          );
        }
        expect(
          fields.map((field) => field.testNameStd).toSet().intersection({
            'Semen Analysis Motility',
          }),
          isEmpty,
        );
      }

      expect(
        parser
            .parsePlainText('Report date 2026-11-13\nMotility 48 %')
            .single
            .testNameStd,
        'Motility',
      );
    },
  );

  test('keeps progressive and total motility mappings separate', () {
    final fields = parser.parsePlainText('''
Report date 2026-11-13
Progressive motility 48 %
Total motility 62 %
''');

    expect(fields.map((field) => field.testNameStd).toSet(), {
      'Progressive Motility',
      'Total Motility',
    });
    expect(parser.normaliser.matchTest('Motility').canonicalName, isNull);
  });

  test(
    'normalizes CBC unit spellings without reading the multiplier as value',
    () {
      const units = [
        '×10³/µL',
        'x10^3/uL',
        '10^3/µL',
        '×10^3/µL',
        '10³/μL',
        '�10�/�L',
      ];

      for (final unit in units) {
        final fields = parser.parsePlainText(
          'Report date 2026-09-03\nTotal WBC count 8.4 $unit',
        );
        expect(fields, hasLength(1), reason: unit);
        expect(fields.single.testNameStd, 'WBC Count');
        expect(fields.single.value, 8.4, reason: unit);
        expect(fields.single.unit, '×10³/µL', reason: unit);
      }
    },
  );

  test('normalizes Greek test-name lookalikes and thyroid-unit variants', () {
    final amh = parser.parsePlainText(
      'Report date 2026-12-20\nΑΜΗ 5.3 ng/mL',
      sourceConfidence: 0.95,
    );
    final insulin = parser.parsePlainText(
      'Report date 2026-12-20\nFasting Insulin 14.6 ulU/mL',
      sourceConfidence: 0.95,
    );

    expect(amh.single.testNameStd, 'AMH');
    expect(amh.single.value, 5.3);
    expect(amh.single.confidence, greaterThanOrEqualTo(0.85));
    expect(insulin.single.testNameStd, 'Fasting Insulin');
    expect(insulin.single.unit, 'uIU/mL');
    expect(insulin.single.confidence, greaterThanOrEqualTo(0.85));
  });

  test('normalizes LH and FSH milli-unit OCR lookalikes', () {
    final fields = parser.parsePlainText(
      'Report date 2026-12-20\nLH 9.1 mlU/mL\nFSH 6.0 m1U/mL',
      sourceConfidence: 0.95,
    );

    expect(fields.map((field) => field.testNameStd), ['LH', 'FSH']);
    expect(fields.map((field) => field.unit), ['mIU/mL', 'mIU/mL']);
    expect(
      fields.map((field) => field.confidence),
      everyElement(greaterThanOrEqualTo(0.95)),
    );
  });

  test('non-finite source confidence uses a nonzero parsed-text fallback', () {
    final fields = parser.parsePlainText(
      'Report date 2026-12-20\nHemoglobin 12.6 g/dL',
      sourceConfidence: double.nan,
    );

    expect(fields.single.confidence.isFinite, isTrue);
    expect(fields.single.confidence, greaterThanOrEqualTo(0.85));
  });

  test(
    'extracts female CBC values, units, and pregnancy context from PDFs',
    () {
      const expected = {
        'Female_Antenatal_01_CBC.pdf': (11.6, 8.4, 242.0, 15, 3),
        'Female_Antenatal_02_HB.pdf': (11.4, null, null, 18, 1),
        'Female_Antenatal_03_CBC.pdf': (11.8, 9.1, 251.0, 21, 3),
        'Female_Antenatal_04_CBC.pdf': (11.5, 8.7, 246.0, 24, 3),
        'Female_Antenatal_05_NEW_CBC.pdf': (11.7, 9.0, 249.0, 27, 3),
      };

      for (final entry in expected.entries) {
        final fields = parser.parsePlainText(fixtureText[entry.key]!);
        final byName = {for (final field in fields) field.testNameStd: field};
        final (hemoglobin, wbc, platelets, week, count) = entry.value;

        expect(fields, hasLength(count), reason: entry.key);
        expect(byName['Hemoglobin']!.value, hemoglobin, reason: entry.key);
        expect(byName['Hemoglobin']!.unit, 'g/dL', reason: entry.key);
        expect(byName['Hemoglobin']!.date, isNotNull, reason: entry.key);
        expect(byName['Hemoglobin']!.stage, 'pregnancy', reason: entry.key);
        expect(byName['Hemoglobin']!.trimester, 2, reason: entry.key);
        expect(byName['Hemoglobin']!.pregnancyWeek, week, reason: entry.key);

        if (wbc != null) {
          expect(byName['WBC Count']!.value, wbc, reason: entry.key);
          expect(byName['WBC Count']!.unit, '×10³/µL', reason: entry.key);
        } else {
          expect(byName.containsKey('WBC Count'), isFalse, reason: entry.key);
        }
        if (platelets != null) {
          expect(byName['Platelet Count']!.value, platelets, reason: entry.key);
          expect(byName['Platelet Count']!.unit, '×10³/µL', reason: entry.key);
        } else {
          expect(
            byName.containsKey('Platelet Count'),
            isFalse,
            reason: entry.key,
          );
        }
      }
    },
  );

  test('does not infer trimester or week from unrelated report text', () {
    final fields = parser.parsePlainText(
      'Report date 2026-11-13\nSemen volume 2.4 mL',
    );

    expect(fields.single.stage, isNull);
    expect(fields.single.trimester, isNull);
    expect(fields.single.pregnancyWeek, isNull);
  });
}
