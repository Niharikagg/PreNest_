import '../../core/contracts/database_service.dart';
import '../../core/models/medical_report.dart';
import '../../core/models/report_test_result.dart';
import '../../core/models/verified_result.dart';

class DemoReportSeeder {
  DemoReportSeeder(this._database);

  static const seedKey = 'synthetic_demo_reports_v1';
  static const pcosSeedKey = 'pcos_demo_reports_v1';
  final DatabaseService _database;

  Future<void> seedIfNeeded() =>
      _database.seedReportsOnce(seedKey, historicalReports);

  Future<void> seedPcosIfNeeded() =>
      _database.seedReportsOnce(pcosSeedKey, pcosHistoricalReports);

  /// Historical period / PCOS panel reports for Her (`primary_user`) matching
  /// `assets/demo_reports/report1_jan.pdf` .. `report4_oct.pdf`.
  static final List<MedicalReport> pcosHistoricalReports = List.unmodifiable([
    _pcosReport(
      1,
      DateTime.utc(2026, 1, 10),
      sourceName: 'report1_jan.pdf',
      hemoglobin: 10.8,
      fbs: 112,
      hba1c: 5.9,
      insulin: 28.4,
      tsh: 4.8,
      lh: 14.2,
      fsh: 5.1,
      prolactin: 26.1,
      amh: 7.8,
      testosterone: 68,
    ),
    _pcosReport(
      2,
      DateTime.utc(2026, 4, 11),
      sourceName: 'report2_apr.pdf',
      hemoglobin: 11.3,
      fbs: 106,
      hba1c: 5.8,
      insulin: 24.1,
      tsh: 4.1,
      lh: 12.9,
      fsh: 5.3,
      prolactin: 23.9,
      amh: 7.1,
      testosterone: 59,
    ),
    _pcosReport(
      3,
      DateTime.utc(2026, 7, 12),
      sourceName: 'report3_jul.pdf',
      hemoglobin: 11.9,
      fbs: 101,
      hba1c: 5.7,
      insulin: 20.3,
      tsh: 3.6,
      lh: 11.4,
      fsh: 5.6,
      prolactin: 21.0,
      amh: 6.4,
      testosterone: 52,
    ),
    _pcosReport(
      4,
      DateTime.utc(2026, 10, 10),
      sourceName: 'report4_oct.pdf',
      hemoglobin: 12.2,
      fbs: 96,
      hba1c: 5.5,
      insulin: 17.8,
      tsh: 3.1,
      lh: 10.2,
      fsh: 5.8,
      prolactin: 19.4,
      amh: 5.9,
      testosterone: 47,
    ),
  ]);

  static MedicalReport _pcosReport(
    int number,
    DateTime date, {
    required String sourceName,
    required double hemoglobin,
    required double fbs,
    required double hba1c,
    required double insulin,
    required double tsh,
    required double lh,
    required double fsh,
    required double prolactin,
    required double amh,
    required double testosterone,
  }) {
    final reportId = 'demo_pcos_report_${number.toString().padLeft(2, '0')}';
    return MedicalReport(
      id: reportId,
      personId: 'primary_user',
      reportDate: date,
      stage: 'trying',
      trimester: null,
      pregnancyWeek: null,
      sourceName: sourceName,
      provenance: RecordProvenance.syntheticDemo,
      results: [
        _result(reportId, 'Hemoglobin', hemoglobin, 'g/dL'),
        _result(reportId, 'Fasting Blood Sugar', fbs, 'mg/dL'),
        _result(reportId, 'HbA1c', hba1c, '%'),
        _result(reportId, 'Fasting Insulin', insulin, 'uIU/mL'),
        _result(reportId, 'TSH', tsh, 'uIU/mL'),
        _result(reportId, 'LH', lh, 'mIU/mL'),
        _result(reportId, 'FSH', fsh, 'mIU/mL'),
        _result(reportId, 'Prolactin', prolactin, 'ng/mL'),
        _result(reportId, 'AMH', amh, 'ng/mL'),
        _result(reportId, 'Serum Testosterone', testosterone, 'ng/dL'),
      ],
    );
  }

  static final List<MedicalReport> historicalReports = List.unmodifiable([
    _maleReport(
      1,
      DateTime.utc(2026, 11, 13),
      volume: 2.4,
      concentration: 42,
      progressiveMotility: 48,
      totalMotility: 62,
    ),
    _maleReport(
      2,
      DateTime.utc(2026, 11, 20),
      volume: 2.1,
      concentration: 38,
      progressiveMotility: 45,
      totalMotility: 60,
    ),
    _maleReport(
      3,
      DateTime.utc(2026, 11, 27),
      volume: 2.7,
      concentration: 46,
      progressiveMotility: 52,
      totalMotility: 66,
    ),
    _maleReport(
      4,
      DateTime.utc(2026, 12, 4),
      volume: 2.3,
      concentration: 40,
      progressiveMotility: 47,
      totalMotility: 61,
    ),
    _femaleReport(
      1,
      DateTime.utc(2026, 9, 3),
      pregnancyWeek: 15,
      hemoglobin: 11.6,
      wbc: 8.4,
      platelets: 242,
    ),
    _femaleReport(
      2,
      DateTime.utc(2026, 9, 24),
      pregnancyWeek: 18,
      hemoglobin: 11.4,
    ),
    _femaleReport(
      3,
      DateTime.utc(2026, 10, 15),
      pregnancyWeek: 21,
      hemoglobin: 11.8,
      wbc: 9.1,
      platelets: 251,
    ),
    _femaleReport(
      4,
      DateTime.utc(2026, 11, 5),
      pregnancyWeek: 24,
      hemoglobin: 11.5,
      wbc: 8.7,
      platelets: 246,
    ),
  ]);

  static MedicalReport _maleReport(
    int number,
    DateTime date, {
    required double volume,
    required double concentration,
    required double progressiveMotility,
    required double totalMotility,
  }) {
    final reportId = 'demo_male_report_${number.toString().padLeft(2, '0')}';
    return MedicalReport(
      id: reportId,
      personId: 'secondary_user',
      reportDate: date,
      stage: null,
      trimester: null,
      pregnancyWeek: null,
      sourceName:
          'Male_Semen_Analysis_${number.toString().padLeft(2, '0')}.pdf',
      provenance: RecordProvenance.syntheticDemo,
      results: [
        _result(reportId, 'Semen Volume', volume, 'mL'),
        _result(reportId, 'Sperm Concentration', concentration, 'million/mL'),
        _result(reportId, 'Progressive Motility', progressiveMotility, '%'),
        _result(reportId, 'Total Motility', totalMotility, '%'),
      ],
    );
  }

  static MedicalReport _femaleReport(
    int number,
    DateTime date, {
    required int pregnancyWeek,
    required double hemoglobin,
    double? wbc,
    double? platelets,
  }) {
    final reportId = 'demo_female_report_${number.toString().padLeft(2, '0')}';
    final results = <ReportTestResult>[
      _result(reportId, 'Hemoglobin', hemoglobin, 'g/dL'),
      if (wbc != null) _result(reportId, 'WBC Count', wbc, '×10³/µL'),
      if (platelets != null)
        _result(reportId, 'Platelet Count', platelets, '×10³/µL'),
    ];
    final suffix = number == 2 ? 'HB' : 'CBC';
    return MedicalReport(
      id: reportId,
      personId: 'primary_user',
      reportDate: date,
      stage: 'pregnancy',
      trimester: 2,
      pregnancyWeek: pregnancyWeek,
      sourceName:
          'Female_Antenatal_${number.toString().padLeft(2, '0')}_$suffix.pdf',
      provenance: RecordProvenance.syntheticDemo,
      results: results,
    );
  }

  static ReportTestResult _result(
    String reportId,
    String testName,
    double value,
    String unit,
  ) {
    final id = '${reportId}_${testName.toLowerCase().replaceAll(' ', '_')}';
    return ReportTestResult(
      id: id,
      testNameStd: testName,
      value: value,
      unit: unit,
      status: VerificationStatus.confirmed,
      provenance: RecordProvenance.syntheticDemo,
    );
  }
}
