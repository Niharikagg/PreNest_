import '../contracts/database_service.dart';
import '../contracts/app_metadata_store.dart';
import '../models/medical_report.dart';
import '../models/verified_result.dart';

class SessionDatabaseService implements DatabaseService, AppMetadataStore {
  SessionDatabaseService({List<MedicalReport> initialReports = const []})
    : _reports = List.of(initialReports);

  List<MedicalReport> _reports;
  final Set<String> _seedKeys = {};
  final Map<String, String> _metadata = {};

  @override
  Future<void> initialize() async {}

  @override
  Future<void> saveReport(MedicalReport report) async {
    if (_reports.any((saved) => saved.id == report.id)) {
      throw StateError('A report with ID ${report.id} already exists.');
    }
    _reports.add(report);
  }

  @override
  Future<void> seedReportsOnce(
    String seedKey,
    List<MedicalReport> reports,
  ) async {
    if (seedKey.trim().isEmpty) {
      throw ArgumentError.value(seedKey, 'seedKey', 'Must not be empty.');
    }
    if (reports.isEmpty) {
      throw ArgumentError.value(reports, 'reports', 'Must not be empty.');
    }
    if (_seedKeys.contains(seedKey)) return;
    final existingIds = _reports.map((report) => report.id).toSet();
    final seededIds = <String>{};
    for (final report in reports) {
      if (existingIds.contains(report.id) || !seededIds.add(report.id)) {
        throw StateError('A report with ID ${report.id} already exists.');
      }
    }
    _reports.addAll(reports);
    _seedKeys.add(seedKey);
  }

  @override
  Future<List<MedicalReport>> getReportsByPerson(String personId) async {
    final reports = _reports
        .where((report) => report.personId == personId)
        .toList();
    reports.sort(_compareReports);
    return reports;
  }

  @override
  Future<List<MedicalReport>> getAllReports() async {
    final reports = List<MedicalReport>.of(_reports);
    reports.sort(_compareReports);
    return reports;
  }

  @override
  Future<List<VerifiedResult>> getAllVerifiedResults() async => _reports
      .expand((report) => report.toVerifiedResults())
      .toList(growable: false);

  @override
  Future<String?> readAppMetadata(String key) async => _metadata[key];

  @override
  Future<Map<String, String>> readAppMetadataByPrefix(String prefix) async =>
      Map.fromEntries(
        _metadata.entries.where((entry) => entry.key.startsWith(prefix)),
      );

  @override
  Future<void> writeAppMetadata(String key, String value) async {
    _metadata[key] = value;
  }

  int _compareReports(MedicalReport left, MedicalReport right) {
    final dateOrder = left.reportDate.compareTo(right.reportDate);
    return dateOrder != 0 ? dateOrder : left.id.compareTo(right.id);
  }

  @override
  Future<void> close() async {
    _reports = [];
    _seedKeys.clear();
    _metadata.clear();
  }
}
