import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:prenest/core/data/local_database_service.dart';
import 'package:prenest/core/models/medical_report.dart';
import 'package:prenest/core/models/report_test_result.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/demo/demo_report_seeder.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late String databasePath;
  late LocalDatabaseService database;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('prenest_reports_test_');
    databasePath = p.join(directory.path, 'prenest.db');
    database = _openDatabase(databasePath);
    await database.initialize();
  });

  tearDown(() async {
    await database.close();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test(
    'seeds exactly eight historical reports and their exact results',
    () async {
      await DemoReportSeeder(database).seedIfNeeded();

      final reports = await database.getAllReports();
      final results = await database.getAllVerifiedResults();

      expect(reports, hasLength(8));
      expect(results, hasLength(26));
      expect(
        reports.where(
          (report) => report.provenance == RecordProvenance.syntheticDemo,
        ),
        hasLength(8),
      );
      expect(
        reports.every((report) => !report.sourceName!.contains('05_NEW')),
        isTrue,
      );

      final maleReports = await database.getReportsByPerson('secondary_user');
      expect(maleReports, hasLength(4));
      final expectedMale = [
        (DateTime.utc(2026, 11, 13), [2.4, 42.0, 48.0, 62.0]),
        (DateTime.utc(2026, 11, 20), [2.1, 38.0, 45.0, 60.0]),
        (DateTime.utc(2026, 11, 27), [2.7, 46.0, 52.0, 66.0]),
        (DateTime.utc(2026, 12, 4), [2.3, 40.0, 47.0, 61.0]),
      ];
      for (var index = 0; index < expectedMale.length; index++) {
        expect(maleReports[index].reportDate, expectedMale[index].$1);
        expect(_valuesByTest(maleReports[index].results), {
          'Semen Volume': expectedMale[index].$2[0],
          'Sperm Concentration': expectedMale[index].$2[1],
          'Progressive Motility': expectedMale[index].$2[2],
          'Total Motility': expectedMale[index].$2[3],
        });
      }

      final femaleReports = await database.getReportsByPerson('primary_user');
      expect(femaleReports, hasLength(4));
      expect(femaleReports.map((report) => report.trimester), everyElement(2));
      expect(femaleReports.map((report) => report.pregnancyWeek), [
        15,
        18,
        21,
        24,
      ]);
      final expectedFemale = [
        (DateTime.utc(2026, 9, 3), 11.6, 8.4, 242.0, 3),
        (DateTime.utc(2026, 9, 24), 11.4, null, null, 1),
        (DateTime.utc(2026, 10, 15), 11.8, 9.1, 251.0, 3),
        (DateTime.utc(2026, 11, 5), 11.5, 8.7, 246.0, 3),
      ];
      for (var index = 0; index < expectedFemale.length; index++) {
        final expected = expectedFemale[index];
        final report = femaleReports[index];
        expect(report.reportDate, expected.$1);
        expect(report.results, hasLength(expected.$5));
        expect(_valuesByTest(report.results), {
          'Hemoglobin': expected.$2,
          if (expected.$3 != null) 'WBC Count': expected.$3,
          if (expected.$4 != null) 'Platelet Count': expected.$4,
        });
      }
    },
  );

  test('seeding is idempotent', () async {
    final seeder = DemoReportSeeder(database);
    await seeder.seedIfNeeded();
    await seeder.seedIfNeeded();

    expect(await database.getAllReports(), hasLength(8));
    expect(await database.getAllVerifiedResults(), hasLength(26));
  });

  test('removing synthetic demo reports preserves user records', () async {
    final userReport = MedicalReport(
      id: 'preserved_user_report',
      personId: 'primary_user',
      reportDate: DateTime.utc(2026, 12, 10),
      stage: null,
      trimester: null,
      pregnancyWeek: null,
      sourceName: 'user-report.pdf',
      provenance: RecordProvenance.userVerified,
      results: const [
        ReportTestResult(
          id: 'preserved_user_result',
          testNameStd: 'Hemoglobin',
          value: 12.2,
          unit: 'g/dL',
          status: VerificationStatus.confirmed,
          provenance: RecordProvenance.userVerified,
        ),
      ],
    );
    await DemoReportSeeder(database).seedIfNeeded();
    await database.saveReport(userReport);

    await database.removeSyntheticDemoReports();

    expect((await database.getAllReports()).map((report) => report.id), [
      'preserved_user_report',
    ]);
    expect(
      (await database.getAllVerifiedResults()).single.provenance,
      RecordProvenance.userVerified,
    );
  });

  test('male and female reports and results remain isolated', () async {
    await DemoReportSeeder(database).seedIfNeeded();

    final male = await database.getReportsByPerson('secondary_user');
    final female = await database.getReportsByPerson('primary_user');

    expect(male.every((report) => report.personId == 'secondary_user'), isTrue);
    expect(female.every((report) => report.personId == 'primary_user'), isTrue);
    expect(male.expand((report) => report.results), hasLength(16));
    expect(female.expand((report) => report.results), hasLength(10));
  });

  test(
    'results load through their parent report with provenance intact',
    () async {
      await DemoReportSeeder(database).seedIfNeeded();

      final reports = await database.getAllReports();
      for (final report in reports) {
        expect(report.results, isNotEmpty);
        expect(
          report.results.every(
            (result) => result.provenance == RecordProvenance.syntheticDemo,
          ),
          isTrue,
        );
      }

      final projected = await database.getAllVerifiedResults();
      expect(
        projected.every(
          (result) =>
              result.reportId != null &&
              result.provenance == RecordProvenance.syntheticDemo,
        ),
        isTrue,
      );
    },
  );

  test(
    'reports and seeded data survive closing and reopening the database',
    () async {
      await DemoReportSeeder(database).seedIfNeeded();
      await database.close();

      database = _openDatabase(databasePath);
      await database.initialize();
      await DemoReportSeeder(database).seedIfNeeded();

      final reports = await database.getAllReports();
      final results = await database.getAllVerifiedResults();
      expect(reports, hasLength(8));
      expect(results, hasLength(26));
      final femaleReports = await database.getReportsByPerson('primary_user');
      expect(femaleReports.map((report) => report.pregnancyWeek), [
        15,
        18,
        21,
        24,
      ]);
      expect(
        results.every(
          (result) => result.provenance == RecordProvenance.syntheticDemo,
        ),
        isTrue,
      );
    },
  );

  test(
    'version 1 upgrades and persists the original-document reference',
    () async {
      final oldPath = p.join(directory.path, 'legacy.db');
      final legacy = await databaseFactoryFfi.openDatabase(
        oldPath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
            CREATE TABLE medical_reports (
              id TEXT PRIMARY KEY,
              person_id TEXT NOT NULL,
              report_date INTEGER NOT NULL,
              stage TEXT,
              trimester INTEGER,
              pregnancy_week INTEGER,
              source_name TEXT,
              provenance TEXT NOT NULL
            )
          ''');
            await db.execute('''
            CREATE TABLE report_test_results (
              id TEXT PRIMARY KEY,
              report_id TEXT NOT NULL,
              test_name_std TEXT NOT NULL,
              value REAL NOT NULL,
              unit TEXT NOT NULL,
              status TEXT NOT NULL,
              provenance TEXT NOT NULL,
              FOREIGN KEY (report_id) REFERENCES medical_reports(id)
            )
          ''');
            await db.execute(
              'CREATE TABLE app_metadata (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
            );
            await db.insert('medical_reports', {
              'id': 'legacy_report',
              'person_id': 'primary_user',
              'report_date': DateTime.utc(2026, 12, 10).millisecondsSinceEpoch,
              'source_name': 'legacy.png',
              'provenance': RecordProvenance.userVerified.name,
            });
            await db.insert('report_test_results', {
              'id': 'legacy_result',
              'report_id': 'legacy_report',
              'test_name_std': 'Hemoglobin',
              'value': 11.7,
              'unit': 'g/dL',
              'status': VerificationStatus.confirmed.name,
              'provenance': RecordProvenance.userVerified.name,
            });
          },
        ),
      );
      await legacy.close();

      final upgraded = _openDatabase(oldPath);
      await upgraded.initialize();
      addTearDown(upgraded.close);

      final oldReport = (await upgraded.getAllReports()).single;
      expect(oldReport.id, 'legacy_report');
      expect(oldReport.originalDocumentPath, isNull);

      final newReport = MedicalReport(
        id: 'report_with_original',
        personId: 'primary_user',
        reportDate: DateTime.utc(2026, 12, 11),
        stage: null,
        trimester: null,
        pregnancyWeek: null,
        sourceName: 'report.png',
        originalDocumentPath: p.join(
          'report_documents',
          'report_with_original',
          'original.png',
        ),
        provenance: RecordProvenance.userVerified,
        results: const [
          ReportTestResult(
            id: 'report_with_original_hb',
            testNameStd: 'Hemoglobin',
            value: 11.7,
            unit: 'g/dL',
            status: VerificationStatus.confirmed,
            provenance: RecordProvenance.userVerified,
          ),
        ],
      );
      await upgraded.saveReport(newReport);
      await upgraded.close();

      final reopened = _openDatabase(oldPath);
      await reopened.initialize();
      addTearDown(reopened.close);
      final persisted = (await reopened.getAllReports()).singleWhere(
        (report) => report.id == newReport.id,
      );
      expect(persisted.originalDocumentPath, newReport.originalDocumentPath);
      expect((await reopened.getAllReports()).map((report) => report.id), [
        'legacy_report',
        'report_with_original',
      ]);
    },
  );

  test(
    'failed report transaction leaves no parent or partial results',
    () async {
      const provenance = RecordProvenance.userVerified;
      final invalidReport = MedicalReport(
        id: 'transaction_report',
        personId: 'transaction_user',
        reportDate: DateTime.utc(2026, 12, 11),
        stage: 'pregnancy',
        trimester: null,
        pregnancyWeek: null,
        sourceName: 'transaction.pdf',
        provenance: provenance,
        results: const [
          ReportTestResult(
            id: 'duplicate_result',
            testNameStd: 'Hemoglobin',
            value: 11.7,
            unit: 'g/dL',
            status: VerificationStatus.confirmed,
            provenance: provenance,
          ),
          ReportTestResult(
            id: 'duplicate_result',
            testNameStd: 'WBC Count',
            value: 9.0,
            unit: '×10³/µL',
            status: VerificationStatus.confirmed,
            provenance: provenance,
          ),
        ],
      );

      await expectLater(
        database.saveReport(invalidReport),
        throwsA(isA<DatabaseException>()),
      );

      expect(await database.getReportsByPerson('transaction_user'), isEmpty);
      expect(await database.getAllVerifiedResults(), isEmpty);
    },
  );

  test('seeding does not overwrite pre-existing user reports', () async {
    const provenance = RecordProvenance.userVerified;
    final userReport = MedicalReport(
      id: 'user_report_1',
      personId: 'primary_user',
      reportDate: DateTime.utc(2026, 12, 10),
      stage: 'pregnancy',
      trimester: null,
      pregnancyWeek: null,
      sourceName: 'user-report.pdf',
      provenance: provenance,
      results: const [
        ReportTestResult(
          id: 'user_result_1',
          testNameStd: 'Hemoglobin',
          value: 12.2,
          unit: 'g/dL',
          status: VerificationStatus.confirmed,
          provenance: provenance,
        ),
      ],
    );
    await database.saveReport(userReport);

    await DemoReportSeeder(database).seedIfNeeded();

    final reports = await database.getReportsByPerson('primary_user');
    final preserved = reports.singleWhere(
      (report) => report.id == 'user_report_1',
    );
    expect(preserved.results.single.value, 12.2);
    expect(preserved.provenance, RecordProvenance.userVerified);
    expect(
      reports.where(
        (report) => report.provenance == RecordProvenance.syntheticDemo,
      ),
      hasLength(4),
    );
  });
}

LocalDatabaseService _openDatabase(String path) {
  return LocalDatabaseService(
    databasePath: path,
    databaseOpener: (databasePath, options) =>
        databaseFactoryFfi.openDatabase(databasePath, options: options),
  );
}

Map<String, double> _valuesByTest(List<ReportTestResult> results) {
  return {for (final result in results) result.testNameStd: result.value};
}
