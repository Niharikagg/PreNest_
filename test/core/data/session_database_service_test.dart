import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/core/data/session_database_service.dart';
import 'package:prenest/core/models/medical_report.dart';
import 'package:prenest/core/models/report_test_result.dart';
import 'package:prenest/core/models/verified_result.dart';

void main() {
  test(
    'keeps new reports only in this session and retains saved baseline',
    () async {
      final savedReport = _report('saved', DateTime.utc(2026, 1, 1));
      final session = SessionDatabaseService(initialReports: [savedReport]);
      final sessionReport = _report('session', DateTime.utc(2026, 1, 2));

      await session.saveReport(sessionReport);
      expect(await session.getAllReports(), [savedReport, sessionReport]);
      expect(await session.getAllVerifiedResults(), hasLength(2));

      await session.close();
      final nextSession = SessionDatabaseService(initialReports: [savedReport]);
      expect(await nextSession.getAllReports(), [savedReport]);
    },
  );
}

MedicalReport _report(String id, DateTime date) {
  return MedicalReport(
    id: id,
    personId: 'primary_user',
    reportDate: date,
    stage: null,
    trimester: null,
    pregnancyWeek: null,
    sourceName: '$id.pdf',
    provenance: RecordProvenance.userVerified,
    results: [
      ReportTestResult(
        id: '${id}_result',
        testNameStd: 'Hemoglobin',
        value: 12.0,
        unit: 'g/dL',
        status: VerificationStatus.confirmed,
        provenance: RecordProvenance.userVerified,
      ),
    ],
  );
}
