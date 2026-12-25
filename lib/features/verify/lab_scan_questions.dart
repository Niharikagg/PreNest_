import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/medical_report.dart';
import '../../core/models/report_test_result.dart';
import 'scan_confidence_gate.dart';

/// Visible tag applied to questions generated from a scanned report.
const String kLabScanQuestionTag = 'From Lab Scan';

@immutable
class LabScanQuestion {
  const LabScanQuestion({
    required this.id,
    required this.text,
    this.tag = kLabScanQuestionTag,
  });

  final String id;
  final String text;
  final String tag;
}

/// Questions produced when a saved scan moves a lab far enough to discuss.
List<LabScanQuestion> buildLabScanQuestions({
  required List<ReportTestResult> results,
  required List<MedicalReport> priorReports,
}) {
  final questions = <LabScanQuestion>[];
  final seen = <String>{};
  for (final result in results) {
    final prior = latestPriorReading(
      priorReports,
      testName: result.testNameStd,
    );
    if (prior == null) continue;
    final current = unitsMatch(result.testNameStd, result.unit, prior.unit)
        ? result.value
        : convertLabValue(
            testName: result.testNameStd,
            value: result.value,
            fromUnit: result.unit,
            toUnit: prior.unit,
          );
    if (current == null) continue;
    if (!isSignificantTrendDelta(
      testName: result.testNameStd,
      previous: prior.value,
      current: current,
    )) {
      continue;
    }
    final key = result.testNameStd.toLowerCase();
    if (!seen.add(key)) continue;
    final unit = prior.unit;
    questions.add(
      LabScanQuestion(
        id: 'lab_scan_${result.id}',
        text:
            'My ${result.testNameStd} changed from ${formatLabNumber(prior.value)} $unit '
            'to ${formatLabNumber(current)} $unit since my last saved report. '
            'What should we discuss about this trend?',
      ),
    );
  }
  return questions;
}

class LabScanQuestionsNotifier extends Notifier<List<LabScanQuestion>> {
  @override
  List<LabScanQuestion> build() => const [];

  void addQuestions(List<LabScanQuestion> incoming) {
    if (incoming.isEmpty) return;
    final seen = state.map((question) => question.text).toSet();
    final fresh = incoming.where((question) => seen.add(question.text));
    state = [...fresh, ...state];
  }
}

final labScanQuestionsProvider =
    NotifierProvider<LabScanQuestionsNotifier, List<LabScanQuestion>>(
      LabScanQuestionsNotifier.new,
    );
