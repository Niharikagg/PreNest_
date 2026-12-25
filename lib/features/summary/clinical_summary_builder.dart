import '../../core/models/medical_report.dart';
import '../../core/models/report_test_result.dart';
import '../symptoms/symptom_day_log.dart';
import '../symptoms/symptom_checker_provider.dart';
import '../trends/reference_range.dart';
import '../verify/scan_confidence_gate.dart';
import 'lab_reference_ranges.dart';

class SavedLabReport {
  const SavedLabReport({
    required this.id,
    required this.reportDate,
    required this.results,
  });

  factory SavedLabReport.fromMedicalReport(MedicalReport report) {
    return SavedLabReport(
      id: report.id,
      reportDate: report.reportDate,
      results: report.results,
    );
  }

  final String id;
  final DateTime reportDate;
  final List<ReportTestResult> results;
}

class RecurringSymptom {
  const RecurringSymptom({
    required this.id,
    required this.title,
    required this.count,
  });

  final String id;
  final String title;
  final int count;
}

class ClinicalLabDelta {
  const ClinicalLabDelta({
    required this.testName,
    required this.previousValue,
    required this.previousUnit,
    required this.latestValue,
    required this.latestUnit,
    required this.isComparable,
    required this.isSignificant,
    required this.isOutsideRange,
    this.referenceRange,
  });

  final String testName;
  final double previousValue;
  final String previousUnit;
  final double latestValue;
  final String latestUnit;
  final bool isComparable;
  final bool isSignificant;
  final bool isOutsideRange;
  final String? referenceRange;
}

class ClinicalSummary {
  const ClinicalSummary({
    required this.totalLoggedDays,
    required this.goodDays,
    required this.mediumDays,
    required this.worseDays,
    required this.topSymptoms,
    required this.worseOrRedFlagDates,
    required this.labDeltas,
    required this.outOfRangeMarkers,
    required this.doctorQuestions,
    this.shareWithPartner = false,
  });

  final int totalLoggedDays;
  final int goodDays;
  final int mediumDays;
  final int worseDays;
  final List<RecurringSymptom> topSymptoms;
  final List<String> worseOrRedFlagDates;
  final List<ClinicalLabDelta> labDeltas;
  final List<String> outOfRangeMarkers;
  final List<String> doctorQuestions;
  final bool shareWithPartner;
}

class ClinicalSummaryBuilder {
  const ClinicalSummaryBuilder({this.referenceRanges = kStandardLabRanges});

  final Map<String, String> referenceRanges;

  ClinicalSummary build({
    required List<SymptomDayLog> recentLogs,
    required List<SavedLabReport> reports,
    required List<String> savedQuestions,
  }) {
    final logs = List<SymptomDayLog>.of(recentLogs)
      ..sort((left, right) => left.dateKey.compareTo(right.dateKey));
    final counts = <String, int>{};
    for (final log in logs) {
      for (final id in log.symptomIds.toSet()) {
        counts.update(id, (count) => count + 1, ifAbsent: () => 1);
      }
    }

    final symptomTitles = {
      for (final item in kSymptomCatalog) item.id: item.title,
    };
    final topSymptoms =
        counts.entries
            .map(
              (entry) => RecurringSymptom(
                id: entry.key,
                title: symptomTitles[entry.key] ?? entry.key,
                count: entry.value,
              ),
            )
            .toList()
          ..sort((left, right) {
            final countOrder = right.count.compareTo(left.count);
            return countOrder != 0
                ? countOrder
                : left.title.compareTo(right.title);
          });

    final latestLogs = logs.where(
      (log) => log.tier == SymptomTier.worse || log.hasRedFlag,
    );
    final labDeltas = _buildLabDeltas(reports);
    final outOfRangeMarkers = _buildOutOfRangeMarkers(reports);
    final questions = <String>[];
    final seenQuestions = <String>{};

    void addQuestion(String question) {
      final trimmed = question.trim();
      if (trimmed.isNotEmpty && seenQuestions.add(trimmed.toLowerCase())) {
        questions.add(trimmed);
      }
    }

    for (final question in savedQuestions) {
      addQuestion(question);
    }
    for (final delta in labDeltas.where(
      (item) => item.isComparable && item.isSignificant,
    )) {
      addQuestion(
        '[From Lab Scan] ${delta.testName} changed from '
        '${formatLabNumber(delta.previousValue)} ${delta.previousUnit} to '
        '${formatLabNumber(delta.latestValue)} ${delta.latestUnit}. '
        'What should we discuss about this change?',
      );
    }
    for (final symptom in topSymptoms.where((item) => item.count >= 2)) {
      addQuestion(
        '[From Symptoms] ${symptom.title} was logged on ${symptom.count} days. '
        'What details should I track or discuss?',
      );
    }
    if (latestLogs.isNotEmpty) {
      addQuestion(
        '[From Symptoms] Review the worse or red-flag symptom entries dated '
        '${latestLogs.map((log) => log.dateKey).join(', ')}.',
      );
    }

    return ClinicalSummary(
      totalLoggedDays: logs.length,
      goodDays: logs.where((log) => log.tier == SymptomTier.good).length,
      mediumDays: logs.where((log) => log.tier == SymptomTier.moderate).length,
      worseDays: logs.where((log) => log.tier == SymptomTier.worse).length,
      topSymptoms: topSymptoms.take(5).toList(growable: false),
      worseOrRedFlagDates: latestLogs
          .map((log) => log.dateKey)
          .toList(growable: false),
      labDeltas: labDeltas,
      outOfRangeMarkers: outOfRangeMarkers,
      doctorQuestions: questions,
    );
  }

  List<ClinicalLabDelta> _buildLabDeltas(List<SavedLabReport> reports) {
    if (reports.length < 2) return const [];
    final sorted = List<SavedLabReport>.of(reports)
      ..sort((left, right) {
        final dateOrder = left.reportDate.compareTo(right.reportDate);
        return dateOrder != 0 ? dateOrder : left.id.compareTo(right.id);
      });
    final latestReport = sorted.last;
    final priorReports = sorted.take(sorted.length - 1).toList()
      ..sort((left, right) {
        final dateOrder = right.reportDate.compareTo(left.reportDate);
        return dateOrder != 0 ? dateOrder : right.id.compareTo(left.id);
      });
    final deltas = <ClinicalLabDelta>[];

    for (final latest in latestReport.results) {
      ReportTestResult? previous;
      for (final report in priorReports) {
        for (final result in report.results) {
          if (result.testNameStd.toLowerCase() ==
              latest.testNameStd.toLowerCase()) {
            previous = result;
            break;
          }
        }
        if (previous != null) break;
      }
      if (previous == null) continue;

      final compatible = unitsMatch(
        latest.testNameStd,
        latest.unit,
        previous.unit,
      );
      final normalizedLatest = compatible
          ? convertLabValue(
              testName: latest.testNameStd,
              value: latest.value,
              fromUnit: latest.unit,
              toUnit: previous.unit,
            )
          : null;
      final comparable = normalizedLatest != null;
      final referenceText = _referenceRangeFor(latest.testNameStd);
      final outsideRange = _isOutsideReferenceRange(
        testName: latest.testNameStd,
        value: latest.value,
        unit: latest.unit,
        rangeText: referenceText,
      );
      deltas.add(
        ClinicalLabDelta(
          testName: latest.testNameStd,
          previousValue: previous.value,
          previousUnit: previous.unit,
          latestValue: latest.value,
          latestUnit: latest.unit,
          isComparable: comparable,
          isSignificant:
              normalizedLatest != null &&
              isSignificantTrendDelta(
                testName: latest.testNameStd,
                previous: previous.value,
                current: normalizedLatest,
              ),
          isOutsideRange: outsideRange,
          referenceRange: referenceText,
        ),
      );
    }
    return deltas;
  }

  String? _referenceRangeFor(String testName) {
    for (final entry in referenceRanges.entries) {
      if (entry.key.toLowerCase() == testName.toLowerCase()) {
        return entry.value;
      }
    }
    return null;
  }

  List<String> _buildOutOfRangeMarkers(List<SavedLabReport> reports) {
    if (reports.isEmpty) return const [];
    final latest = List<SavedLabReport>.of(reports)
      ..sort((left, right) {
        final dateOrder = left.reportDate.compareTo(right.reportDate);
        return dateOrder != 0 ? dateOrder : left.id.compareTo(right.id);
      });
    final markers = <String>[];
    for (final result in latest.last.results) {
      final range = _referenceRangeFor(result.testNameStd);
      if (_isOutsideReferenceRange(
        testName: result.testNameStd,
        value: result.value,
        unit: result.unit,
        rangeText: range,
      )) {
        markers.add(
          '${result.testNameStd}: ${formatLabNumber(result.value)} '
          '${result.unit} (reference $range)',
        );
      }
    }
    return markers;
  }

  bool _isOutsideReferenceRange({
    required String testName,
    required double value,
    required String unit,
    required String? rangeText,
  }) {
    final text = rangeText;
    final range = ReferenceRange.parse(text);
    if (range == null || text == null) return false;
    final referenceUnit = RegExp(r'([A-Za-zµμ%/]+)\s*$')
        .firstMatch(text)
        ?.group(1);
    final comparableValue = referenceUnit == null || referenceUnit == unit
        ? value
        : unitsMatch(testName, unit, referenceUnit)
        ? convertLabValue(
            testName: testName,
            value: value,
            fromUnit: unit,
            toUnit: referenceUnit,
          )
        : null;
    return comparableValue != null && !range.contains(comparableValue);
  }
}
