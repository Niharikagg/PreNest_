import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:prenest/core/data/local_database_service.dart';
import 'package:prenest/core/models/report_test_result.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/core/di.dart';
import 'package:prenest/features/stage/stage.dart';
import 'package:prenest/features/summary/clinical_summary_builder.dart';
import 'package:prenest/features/summary/doctor_summary_provider.dart';
import 'package:prenest/features/summary/doctor_summary_pdf_service.dart';
import 'package:prenest/features/symptoms/symptom_day_log.dart';
import 'package:prenest/features/symptoms/symptom_log_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late LocalDatabaseService database;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('symptom_log_test_');
    final path = p.join(directory.path, 'prenest.db');
    database = LocalDatabaseService(
      databasePath: path,
      databaseOpener: (databasePath, options) =>
          databaseFactoryFfi.openDatabase(databasePath, options: options),
    );
    await database.initialize();
  });

  tearDown(() async {
    await database.close();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test('worse day log survives repository and database reload', () async {
    final date = DateTime(2026, 12, 24, 16);
    final log = SymptomDayLog(
      dateKey: '2026-12-24',
      stage: PregnancyStage.pregnancy,
      tier: SymptomTier.worse,
      symptomIds: const ['preg_red_fetal_movement'],
      notes: 'Movement felt reduced today.',
      hasRedFlag: true,
      updatedAt: DateTime(2026, 12, 24, 17),
    );

    final repository = SymptomLogRepository(database);
    await repository.upsertLog(log);
    expect(
      (await repository.getLogsInRange(date, date)).map((item) => item.dateKey),
      [log.dateKey],
    );
    expect(
      (await repository.getRecentLogs(days: 30)).map((item) => item.dateKey),
      contains(log.dateKey),
    );
    await database.close();
    database = LocalDatabaseService(
      databasePath: p.join(directory.path, 'prenest.db'),
      databaseOpener: (databasePath, options) =>
          databaseFactoryFfi.openDatabase(databasePath, options: options),
    );
    await database.initialize();

    final reloaded = await SymptomLogRepository(database).getLogForDate(date);
    expect(reloaded?.dateKey, '2026-12-24');
    expect(reloaded?.tier, SymptomTier.worse);
    expect(reloaded?.symptomIds, ['preg_red_fetal_movement']);
    expect(reloaded?.notes, 'Movement felt reduced today.');
    expect(reloaded?.hasRedFlag, isTrue);
  });

  test('clinical summary rolls up 30-day tiers and report deltas', () {
    final now = DateTime.now();
    final logs = [
      _log(now.subtract(const Duration(days: 3)), SymptomTier.good, [
        'pcos_cramps',
      ]),
      _log(now.subtract(const Duration(days: 2)), SymptomTier.moderate, [
        'pcos_cramps',
      ]),
      _log(now.subtract(const Duration(days: 1)), SymptomTier.worse, [
        'pcos_severe_pain',
      ], hasRedFlag: true),
    ];
    final reports = [
      _labReport(id: 'prior', date: DateTime.utc(2026, 11, 1), value: 90),
      _labReport(id: 'latest', date: DateTime.utc(2026, 12, 1), value: 150),
    ];

    final summary = const ClinicalSummaryBuilder().build(
      recentLogs: logs,
      reports: reports,
      savedQuestions: const ['Existing question'],
    );

    expect(summary.totalLoggedDays, 3);
    expect(summary.goodDays, 1);
    expect(summary.mediumDays, 1);
    expect(summary.worseDays, 1);
    expect(summary.topSymptoms.first.id, 'pcos_cramps');
    expect(summary.worseOrRedFlagDates, [logs.last.dateKey]);
    expect(summary.labDeltas, hasLength(1));
    expect(summary.labDeltas.single.isSignificant, isTrue);
    expect(summary.labDeltas.single.isOutsideRange, isTrue);
    expect(summary.doctorQuestions, contains('Existing question'));
    expect(
      summary.doctorQuestions.any(
        (question) => question.startsWith('[From Lab Scan]'),
      ),
      isTrue,
    );
    expect(
      summary.doctorQuestions.any(
        (question) => question.startsWith('[From Symptoms]'),
      ),
      isTrue,
    );
    expect(summary.shareWithPartner, isFalse);
  });

  test('saved symptom question appears in Doctor Summary state', () async {
    final container = ProviderContainer(
      overrides: [databaseServiceProvider.overrideWithValue(database)],
    );
    addTearDown(container.dispose);

    await container.read(customDoctorQuestionsProvider.future);
    await container
        .read(customDoctorQuestionsProvider.notifier)
        .addQuestion('[From Symptoms] What details should I track?');

    final summary = container.read(doctorSummaryProvider);
    expect(
      summary.customQuestions,
      contains('[From Symptoms] What details should I track?'),
    );
    expect(
      await const DoctorSummaryPdfService().buildOnePagePdf(summary),
      isNotEmpty,
    );

    final reloadedContainer = ProviderContainer(
      overrides: [databaseServiceProvider.overrideWithValue(database)],
    );
    addTearDown(reloadedContainer.dispose);
    expect(
      await reloadedContainer.read(customDoctorQuestionsProvider.future),
      contains('[From Symptoms] What details should I track?'),
    );
  });
}

SymptomDayLog _log(
  DateTime date,
  SymptomTier tier,
  List<String> symptoms, {
  bool hasRedFlag = false,
}) {
  return SymptomDayLog(
    dateKey: SymptomDayLog.dateKeyFor(date),
    stage: PregnancyStage.trying,
    tier: tier,
    symptomIds: symptoms,
    hasRedFlag: hasRedFlag,
    updatedAt: date,
  );
}

SavedLabReport _labReport({
  required String id,
  required DateTime date,
  required double value,
}) {
  return SavedLabReport(
    id: id,
    reportDate: date,
    results: [
      ReportTestResult(
        id: '${id}_fbs',
        testNameStd: 'Fasting Blood Sugar',
        value: value,
        unit: 'mg/dL',
        status: VerificationStatus.confirmed,
        provenance: RecordProvenance.userVerified,
      ),
    ],
  );
}
