import 'package:flutter/foundation.dart';

import 'verified_result.dart';

@immutable
class ReportTestResult {
  final String id;
  final String testNameStd;
  final double value;
  final String unit;
  final VerificationStatus status;
  final RecordProvenance provenance;

  const ReportTestResult({
    required this.id,
    required this.testNameStd,
    required this.value,
    required this.unit,
    required this.status,
    required this.provenance,
  });
}
