import '../models/medical_report.dart';
import '../models/verified_result.dart';

abstract class DatabaseService {
  Future<void> initialize();

  Future<void> saveReport(MedicalReport report);

  Future<void> seedReportsOnce(String seedKey, List<MedicalReport> reports);

  Future<List<MedicalReport>> getReportsByPerson(String personId);

  Future<List<MedicalReport>> getAllReports();

  Future<List<VerifiedResult>> getAllVerifiedResults();

  Future<void> close();
}
