import 'package:flutter/foundation.dart';

import 'report_test_result.dart';
import 'verified_result.dart';

@immutable
class MedicalReport {
  final String id;
  final String personId;
  final DateTime reportDate;
  final String? stage;
  final int? trimester;
  final int? pregnancyWeek;
  final String? sourceName;
  final String? originalDocumentPath;
  final RecordProvenance provenance;
  final List<ReportTestResult> results;

  const MedicalReport({
    required this.id,
    required this.personId,
    required this.reportDate,
    required this.stage,
    required this.trimester,
    required this.pregnancyWeek,
    required this.sourceName,
    this.originalDocumentPath,
    required this.provenance,
    required this.results,
  });

  List<VerifiedResult> toVerifiedResults() {
    return results
        .map(
          (result) => VerifiedResult(
            id: result.id,
            reportId: id,
            personId: personId,
            testNameStd: result.testNameStd,
            value: result.value,
            unit: result.unit,
            date: reportDate,
            stage: stage ?? '',
            status: result.status,
            provenance: result.provenance,
          ),
        )
        .toList(growable: false);
  }
}
