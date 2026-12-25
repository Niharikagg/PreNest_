import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart' as sqlcipher;

import '../contracts/app_metadata_store.dart';
import '../contracts/database_service.dart';
import '../models/medical_report.dart';
import '../models/report_test_result.dart';
import '../models/verified_result.dart';
import '../security/database_key_manager.dart';
import '../security/flutter_secure_key_storage.dart';
import '../security/key_generator.dart';

class LocalDatabaseService implements DatabaseService, AppMetadataStore {
  LocalDatabaseService({this._databasePath, this._databaseOpener});

  static const _databaseFileName = 'prenest.db';
  static const _databaseVersion = 2;
  final String? _databasePath;
  final Future<sqlcipher.Database> Function(
    String path,
    sqlcipher.OpenDatabaseOptions options,
  )?
  _databaseOpener;

  sqlcipher.Database? _database;
  Future<sqlcipher.Database>? _openingDatabase;

  @override
  Future<void> initialize() async {
    await _getDatabase();
  }

  Future<sqlcipher.Database> _getDatabase() async {
    if (_database != null) return _database!;
    return _openingDatabase ??= _openDatabase();
  }

  Future<sqlcipher.Database> _openDatabase() async {
    final path =
        _databasePath ??
        p.join(await sqlcipher.getDatabasesPath(), _databaseFileName);
    final options = sqlcipher.OpenDatabaseOptions(
      version: _databaseVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _createSchema,
      onUpgrade: _upgradeSchema,
    );
    final database = _databaseOpener == null
        ? await _openEncryptedDatabase(path, options)
        : await _databaseOpener(path, options);
    _database = database;
    return database;
  }

  Future<sqlcipher.Database> _openEncryptedDatabase(
    String path,
    sqlcipher.OpenDatabaseOptions options,
  ) async {
    final keyProvider = DatabaseKeyManager(storage: FlutterSecureKeyStorage());
    final password = KeyGenerator.encodeToHex(
      await keyProvider.getDatabaseKey(),
    );
    return sqlcipher.openDatabase(
      path,
      password: password,
      version: options.version,
      onConfigure: options.onConfigure,
      onCreate: options.onCreate,
      onUpgrade: options.onUpgrade,
      onDowngrade: options.onDowngrade,
      onOpen: options.onOpen,
      readOnly: options.readOnly,
      singleInstance: options.singleInstance,
    );
  }

  Future<void> _createSchema(sqlcipher.Database db, int version) async {
    await db.execute('''
      CREATE TABLE medical_reports (
        id TEXT PRIMARY KEY,
        person_id TEXT NOT NULL,
        report_date INTEGER NOT NULL,
        stage TEXT,
        trimester INTEGER,
        pregnancy_week INTEGER,
        source_name TEXT,
        original_document_path TEXT,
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
        FOREIGN KEY (report_id) REFERENCES medical_reports(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE app_metadata (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX medical_reports_person_date '
      'ON medical_reports(person_id, report_date)',
    );
    await db.execute(
      'CREATE INDEX report_test_results_report '
      'ON report_test_results(report_id)',
    );
  }

  Future<void> _upgradeSchema(
    sqlcipher.Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2 && newVersion >= 2) {
      await db.execute(
        'ALTER TABLE medical_reports ADD COLUMN original_document_path TEXT',
      );
    }
  }

  Future<void> removeSyntheticDemoReports() async {
    final database = await _getDatabase();
    await database.transaction((transaction) async {
      await transaction.delete(
        'medical_reports',
        where: 'provenance = ?',
        whereArgs: [RecordProvenance.syntheticDemo.name],
      );
      await transaction.delete(
        'app_metadata',
        where: 'key = ?',
        whereArgs: ['synthetic_demo_reports_v1'],
      );
    });
  }

  @override
  Future<void> saveReport(MedicalReport report) async {
    _validateReport(report);
    final database = await _getDatabase();
    await database.transaction(
      (transaction) => _insertReport(transaction, report),
    );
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
    for (final report in reports) {
      _validateReport(report);
    }

    final database = await _getDatabase();
    await database.transaction((transaction) async {
      final existing = await transaction.query(
        'app_metadata',
        columns: const ['key'],
        where: 'key = ?',
        whereArgs: [seedKey],
        limit: 1,
      );
      if (existing.isNotEmpty) return;

      for (final report in reports) {
        await _insertReport(transaction, report);
      }
      await transaction.insert('app_metadata', {
        'key': seedKey,
        'value': 'complete',
      });
    });
  }

  Future<void> _insertReport(
    sqlcipher.DatabaseExecutor executor,
    MedicalReport report,
  ) async {
    await executor.insert('medical_reports', {
      'id': report.id,
      'person_id': report.personId,
      'report_date': report.reportDate.millisecondsSinceEpoch,
      'stage': report.stage,
      'trimester': report.trimester,
      'pregnancy_week': report.pregnancyWeek,
      'source_name': report.sourceName,
      'original_document_path': report.originalDocumentPath,
      'provenance': report.provenance.name,
    }, conflictAlgorithm: sqlcipher.ConflictAlgorithm.abort);

    for (final result in report.results) {
      await executor.insert('report_test_results', {
        'id': result.id,
        'report_id': report.id,
        'test_name_std': result.testNameStd,
        'value': result.value,
        'unit': result.unit,
        'status': result.status.name,
        'provenance': result.provenance.name,
      }, conflictAlgorithm: sqlcipher.ConflictAlgorithm.abort);
    }
  }

  @override
  Future<List<MedicalReport>> getReportsByPerson(String personId) async {
    final database = await _getDatabase();
    final rows = await database.query(
      'medical_reports',
      where: 'person_id = ?',
      whereArgs: [personId],
      orderBy: 'report_date ASC, id ASC',
    );
    return _reportsWithResults(database, rows);
  }

  @override
  Future<List<MedicalReport>> getAllReports() async {
    final database = await _getDatabase();
    final rows = await database.query(
      'medical_reports',
      orderBy: 'report_date ASC, id ASC',
    );
    return _reportsWithResults(database, rows);
  }

  Future<List<MedicalReport>> _reportsWithResults(
    sqlcipher.DatabaseExecutor executor,
    List<Map<String, Object?>> rows,
  ) async {
    final reports = <MedicalReport>[];
    for (final row in rows) {
      final resultRows = await executor.query(
        'report_test_results',
        where: 'report_id = ?',
        whereArgs: [row['id']],
        orderBy: 'id ASC',
      );
      reports.add(
        MedicalReport(
          id: row['id']! as String,
          personId: row['person_id']! as String,
          reportDate: DateTime.fromMillisecondsSinceEpoch(
            row['report_date']! as int,
            isUtc: true,
          ),
          stage: row['stage'] as String?,
          trimester: row['trimester'] as int?,
          pregnancyWeek: row['pregnancy_week'] as int?,
          sourceName: row['source_name'] as String?,
          originalDocumentPath: row['original_document_path'] as String?,
          provenance: _provenanceFrom(row['provenance']! as String),
          results: resultRows
              .map(
                (result) => ReportTestResult(
                  id: result['id']! as String,
                  testNameStd: result['test_name_std']! as String,
                  value: (result['value']! as num).toDouble(),
                  unit: result['unit']! as String,
                  status: VerificationStatus.values.byName(
                    result['status']! as String,
                  ),
                  provenance: _provenanceFrom(result['provenance']! as String),
                ),
              )
              .toList(growable: false),
        ),
      );
    }
    return reports;
  }

  @override
  Future<List<VerifiedResult>> getAllVerifiedResults() async {
    final reports = await getAllReports();
    return reports
        .expand((report) => report.toVerifiedResults())
        .toList(growable: false);
  }

  @override
  Future<String?> readAppMetadata(String key) async {
    final database = await _getDatabase();
    final rows = await database.query(
      'app_metadata',
      columns: const ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value']! as String;
  }

  @override
  Future<Map<String, String>> readAppMetadataByPrefix(String prefix) async {
    final database = await _getDatabase();
    final rows = await database.query(
      'app_metadata',
      columns: const ['key', 'value'],
      where: 'substr(key, 1, ?) = ?',
      whereArgs: [prefix.length, prefix],
    );
    return {
      for (final row in rows) row['key']! as String: row['value']! as String,
    };
  }

  @override
  Future<void> writeAppMetadata(String key, String value) async {
    final database = await _getDatabase();
    await database.insert('app_metadata', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: sqlcipher.ConflictAlgorithm.replace);
  }

  RecordProvenance _provenanceFrom(String value) =>
      RecordProvenance.values.byName(value);

  void _validateReport(MedicalReport report) {
    if (report.id.trim().isEmpty || report.personId.trim().isEmpty) {
      throw ArgumentError('Report and person IDs must not be empty.');
    }
    if (report.results.isEmpty) {
      throw ArgumentError('A report must contain at least one test result.');
    }
    if (report.trimester != null &&
        (report.trimester! < 1 || report.trimester! > 3)) {
      throw ArgumentError.value(report.trimester, 'trimester');
    }
    if (report.pregnancyWeek != null &&
        (report.pregnancyWeek! < 1 || report.pregnancyWeek! > 42)) {
      throw ArgumentError.value(report.pregnancyWeek, 'pregnancyWeek');
    }
    for (final result in report.results) {
      if (result.id.trim().isEmpty ||
          result.testNameStd.trim().isEmpty ||
          result.unit.trim().isEmpty ||
          !result.value.isFinite) {
        throw ArgumentError(
          'Every result must have a valid ID, test, value, and unit.',
        );
      }
      if (result.provenance != report.provenance) {
        throw ArgumentError('Result provenance must match its parent report.');
      }
    }
  }

  @override
  Future<void> close() async {
    await _database?.close();
    _database = null;
    _openingDatabase = null;
  }
}
