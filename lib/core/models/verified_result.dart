import 'package:flutter/foundation.dart';

enum VerificationStatus { confirmed, corrected }

enum RecordProvenance { userVerified, syntheticDemo }

@immutable
class VerifiedResult {
  final String id;
  final String? reportId;
  final String personId;
  final String testNameStd;
  final double value;
  final String unit;
  final DateTime date;
  final String stage;
  final VerificationStatus status;
  final RecordProvenance provenance;

  const VerifiedResult({
    required this.id,
    this.reportId,
    required this.personId,
    required this.testNameStd,
    required this.value,
    required this.unit,
    required this.date,
    required this.stage,
    required this.status,
    this.provenance = RecordProvenance.userVerified,
  });
}
