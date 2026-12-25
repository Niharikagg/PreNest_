import '../../core/models/medical_report.dart';
import '../../core/models/report_test_result.dart';
import '../../core/models/verified_result.dart';
import '../profile/profile_provider.dart';

class TrendParameter {
  const TrendParameter({
    required this.label,
    required this.testName,
    required this.unit,
    this.referenceRange,
  });

  final String label;
  final String testName;
  final String unit;
  final String? referenceRange;
}

class TrendChartPoint {
  const TrendChartPoint({
    required this.date,
    required this.value,
    required this.isSynthetic,
  });

  final DateTime date;
  final double? value;
  final bool isSynthetic;
}

class TrendStatistics {
  const TrendStatistics({
    required this.count,
    required this.first,
    required this.latest,
    required this.difference,
    required this.containsSynthetic,
  });

  final int count;
  final TrendChartPoint? first;
  final TrendChartPoint? latest;
  final double? difference;
  final bool containsSynthetic;
}

List<TrendParameter> trendParametersFor(
  PartnerProfile partner, {
  bool periodMode = false,
}) {
  if (partner.role.toLowerCase() == 'him') {
    return const [
      TrendParameter(
        label: 'Semen Volume',
        testName: 'Semen Volume',
        unit: 'mL',
      ),
      TrendParameter(
        label: 'Sperm Concentration',
        testName: 'Sperm Concentration',
        unit: 'million/mL',
      ),
      TrendParameter(
        label: 'Progressive Motility',
        testName: 'Progressive Motility',
        unit: '%',
      ),
      TrendParameter(
        label: 'Total Motility',
        testName: 'Total Motility',
        unit: '%',
      ),
    ];
  }

  if (periodMode) {
    return const [
      TrendParameter(
        label: 'Hemoglobin',
        testName: 'Hemoglobin',
        unit: 'g/dL',
        referenceRange: '12.0 - 15.0 g/dL',
      ),
      TrendParameter(
        label: 'Fasting Blood Sugar',
        testName: 'Fasting Blood Sugar',
        unit: 'mg/dL',
        referenceRange: '70 - 99 mg/dL',
      ),
      TrendParameter(
        label: 'HbA1c',
        testName: 'HbA1c',
        unit: '%',
        referenceRange: '4.0 - 5.6 %',
      ),
      TrendParameter(
        label: 'Fasting Insulin',
        testName: 'Fasting Insulin',
        unit: 'uIU/mL',
        referenceRange: '2.6 - 24.9 uIU/mL',
      ),
      TrendParameter(
        label: 'TSH',
        testName: 'TSH',
        unit: 'uIU/mL',
        referenceRange: '0.4 - 4.0 uIU/mL',
      ),
      TrendParameter(
        label: 'LH',
        testName: 'LH',
        unit: 'mIU/mL',
        referenceRange: '2.4 - 12.6 mIU/mL',
      ),
      TrendParameter(
        label: 'FSH',
        testName: 'FSH',
        unit: 'mIU/mL',
        referenceRange: '3.5 - 12.5 mIU/mL',
      ),
      TrendParameter(
        label: 'Prolactin',
        testName: 'Prolactin',
        unit: 'ng/mL',
        referenceRange: '4.8 - 23.3 ng/mL',
      ),
      TrendParameter(
        label: 'AMH',
        testName: 'AMH',
        unit: 'ng/mL',
        referenceRange: '1.0 - 4.0 ng/mL',
      ),
      TrendParameter(
        label: 'Serum Testosterone',
        testName: 'Serum Testosterone',
        unit: 'ng/dL',
        referenceRange: '8 - 48 ng/dL',
      ),
    ];
  }

  return const [
    TrendParameter(label: 'Haemoglobin', testName: 'Hemoglobin', unit: 'g/dL'),
    TrendParameter(
      label: 'Total WBC Count',
      testName: 'WBC Count',
      unit: '×10³/µL',
    ),
    TrendParameter(
      label: 'Platelet Count',
      testName: 'Platelet Count',
      unit: '×10³/µL',
    ),
  ];
}

List<TrendChartPoint> buildTrendPoints({
  required List<MedicalReport> reports,
  required String personId,
  required TrendParameter parameter,
}) {
  final eligibleReports =
      reports
          .where(
            (report) =>
                report.personId == personId &&
                report.results.isNotEmpty &&
                (report.provenance == RecordProvenance.userVerified ||
                    report.provenance == RecordProvenance.syntheticDemo),
          )
          .toList()
        ..sort((a, b) => a.reportDate.compareTo(b.reportDate));

  return eligibleReports
      .map((report) {
        ReportTestResult? matchingResult;
        for (final result in report.results) {
          if (result.testNameStd == parameter.testName &&
              result.unit == parameter.unit &&
              result.value.isFinite &&
              (result.status == VerificationStatus.confirmed ||
                  result.status == VerificationStatus.corrected) &&
              result.provenance == report.provenance) {
            matchingResult = result;
            break;
          }
        }

        return TrendChartPoint(
          date: report.reportDate,
          value: matchingResult?.value,
          isSynthetic:
              matchingResult != null &&
              report.provenance == RecordProvenance.syntheticDemo,
        );
      })
      .toList(growable: false);
}

TrendStatistics summarizeTrend(List<TrendChartPoint> points) {
  final available = points.where((point) => point.value != null).toList();
  if (available.isEmpty) {
    return const TrendStatistics(
      count: 0,
      first: null,
      latest: null,
      difference: null,
      containsSynthetic: false,
    );
  }

  final first = available.first;
  final latest = available.last;
  return TrendStatistics(
    count: available.length,
    first: first,
    latest: latest,
    difference: available.length > 1 ? latest.value! - first.value! : null,
    containsSynthetic: available.any((point) => point.isSynthetic),
  );
}
