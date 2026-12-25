import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:prenest/core/contracts/database_service.dart';
import 'package:prenest/core/data/local_database_service.dart';
import 'package:prenest/core/di.dart';
import 'package:prenest/core/models/medical_report.dart';
import 'package:prenest/core/models/report_test_result.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/demo/demo_report_seeder.dart';
import 'package:prenest/features/profile/profile_provider.dart';
import 'package:prenest/features/records/records_provider.dart';
import 'package:prenest/features/trends/trend_line_chart.dart';
import 'package:prenest/features/trends/trend_models.dart';
import 'package:prenest/features/trends/trends_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late LocalDatabaseService database;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('trend_analysis_test_');
    database = _openDatabase(p.join(directory.path, 'reports.db'));
    await database.initialize();
  });

  tearDown(() async {
    await database.close();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test('profile parameter selectors contain only their standardized tests', () {
    const couple = CoupleState();
    final herParameters = trendParametersFor(couple.primaryPartner);
    final himParameters = trendParametersFor(couple.secondaryPartner);

    expect(herParameters.map((item) => item.label), [
      'Haemoglobin',
      'Total WBC Count',
      'Platelet Count',
    ]);
    expect(herParameters.map((item) => item.unit), [
      'g/dL',
      '×10³/µL',
      '×10³/µL',
    ]);
    expect(himParameters.map((item) => item.label), [
      'Semen Volume',
      'Sperm Concentration',
      'Progressive Motility',
      'Total Motility',
    ]);
    expect(
      herParameters
          .map((item) => item.testName)
          .toSet()
          .intersection(himParameters.map((item) => item.testName).toSet()),
      isEmpty,
    );
  });

  test(
    'seeded reports produce exact chronological readings for both profiles',
    () async {
      await DemoReportSeeder(database).seedIfNeeded();
      final herReports = await database.getReportsByPerson('primary_user');
      final himReports = await database.getReportsByPerson('secondary_user');

      final him = CoupleState().secondaryPartner;
      final her = CoupleState().primaryPartner;
      final expectedHim = <String, List<double>>{
        'Semen Volume': [2.4, 2.1, 2.7, 2.3],
        'Sperm Concentration': [42, 38, 46, 40],
        'Progressive Motility': [48, 45, 52, 47],
        'Total Motility': [62, 60, 66, 61],
      };
      for (final parameter in trendParametersFor(him)) {
        final points = buildTrendPoints(
          reports: himReports,
          personId: 'secondary_user',
          parameter: parameter,
        );
        expect(points, hasLength(4), reason: parameter.testName);
        expect(points.map((point) => point.date), [
          DateTime.utc(2026, 11, 13),
          DateTime.utc(2026, 11, 20),
          DateTime.utc(2026, 11, 27),
          DateTime.utc(2026, 12, 4),
        ]);
        expect(
          points.map((point) => point.value).toList(),
          expectedHim[parameter.testName],
          reason: parameter.testName,
        );
        expect(points.every((point) => point.isSynthetic), isTrue);
      }

      final expectedHer = <String, List<double?>>{
        'Hemoglobin': [11.6, 11.4, 11.8, 11.5],
        'WBC Count': [8.4, null, 9.1, 8.7],
        'Platelet Count': [242, null, 251, 246],
      };
      for (final parameter in trendParametersFor(her)) {
        final points = buildTrendPoints(
          reports: herReports,
          personId: 'primary_user',
          parameter: parameter,
        );
        expect(points, hasLength(4), reason: parameter.testName);
        expect(
          points.map((point) => point.value).toList(),
          expectedHer[parameter.testName],
          reason: parameter.testName,
        );
        expect(
          points.where((point) => point.value != null),
          hasLength(parameter.testName == 'Hemoglobin' ? 4 : 3),
        );
        if (parameter.testName != 'Hemoglobin') {
          expect(
            points.where((point) => point.value == null).single.date,
            DateTime.utc(2026, 9, 24),
          );
        }
        expect(summarizeTrend(points).containsSynthetic, isTrue);
      }
    },
  );

  test(
    'profile filtering and result eligibility exclude unrelated data',
    () async {
      await DemoReportSeeder(database).seedIfNeeded();
      final allReports = await database.getAllReports();
      final parameter = trendParametersFor(CoupleState().primaryPartner).first;

      final onlyHer = buildTrendPoints(
        reports: allReports,
        personId: 'primary_user',
        parameter: parameter,
      );
      expect(onlyHer.where((point) => point.value != null), hasLength(4));
      expect(
        buildTrendPoints(
          reports: allReports,
          personId: 'secondary_user',
          parameter: parameter,
        ).where((point) => point.value != null),
        isEmpty,
      );

      final mismatchedProvenance = _report(
        id: 'mismatched-provenance',
        personId: 'primary_user',
        date: DateTime.utc(2026, 12, 1),
        reportProvenance: RecordProvenance.userVerified,
        resultProvenance: RecordProvenance.syntheticDemo,
      );
      final incompatibleUnit = _report(
        id: 'incompatible-unit',
        personId: 'primary_user',
        date: DateTime.utc(2026, 12, 2),
        reportProvenance: RecordProvenance.userVerified,
        resultProvenance: RecordProvenance.userVerified,
        unit: 'g/dl',
      );
      final points = buildTrendPoints(
        reports: [
          ...await database.getReportsByPerson('primary_user'),
          mismatchedProvenance,
          incompatibleUnit,
        ],
        personId: 'primary_user',
        parameter: parameter,
      );
      expect(points.skip(4).map((point) => point.value), [null, null]);
    },
  );

  test(
    'summary uses available readings only and reports factual differences',
    () async {
      await DemoReportSeeder(database).seedIfNeeded();
      final reports = await database.getReportsByPerson('primary_user');
      final parameter = trendParametersFor(CoupleState().primaryPartner)[1];
      final points = buildTrendPoints(
        reports: reports,
        personId: 'primary_user',
        parameter: parameter,
      );
      final summary = summarizeTrend(points);

      expect(summary.count, 3);
      expect(summary.first!.value, 8.4);
      expect(summary.latest!.value, 8.7);
      expect(summary.difference, closeTo(0.3, 0.000001));
    },
  );

  test('single reading has no calculated difference', () {
    final summary = summarizeTrend([
      TrendChartPoint(
        date: DateTime.utc(2026, 12, 4),
        value: 2.3,
        isSynthetic: true,
      ),
    ]);

    expect(summary.count, 1);
    expect(summary.first?.value, 2.3);
    expect(summary.latest?.value, 2.3);
    expect(summary.difference, isNull);
  });

  test('report save invalidates only that profile history provider', () async {
    await DemoReportSeeder(database).seedIfNeeded();
    final countingDatabase = _CountingDatabase(database);
    final container = _container(countingDatabase);
    addTearDown(container.dispose);

    final herBefore = await container.read(
      reportsByPersonProvider('primary_user').future,
    );
    final himBefore = await container.read(
      reportsByPersonProvider('secondary_user').future,
    );
    expect(herBefore, hasLength(4));
    expect(himBefore, hasLength(4));
    expect(countingDatabase.reads, {'primary_user': 1, 'secondary_user': 1});

    await container
        .read(recordsProvider.notifier)
        .saveReport(_newHerReport(value: 12.0));

    final herAfter = await container.read(
      reportsByPersonProvider('primary_user').future,
    );
    final himAfter = await container.read(
      reportsByPersonProvider('secondary_user').future,
    );
    expect(herAfter, hasLength(5));
    expect(himAfter, hasLength(4));
    expect(herAfter.last.results.single.value, 12.0);
    expect(countingDatabase.reads, {'primary_user': 2, 'secondary_user': 1});
  });

  testWidgets(
    'dashboard switches profiles and refreshes after a verified save',
    (tester) async {
      await tester.runAsync(() => DemoReportSeeder(database).seedIfNeeded());
      final persistedReports = await tester.runAsync(database.getAllReports);
      final widgetDatabase = _MemoryDatabase(persistedReports!);
      final container = _container(widgetDatabase);
      addTearDown(container.dispose);
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: TrendsScreen())),
        ),
      );
      await _pumpFrames(tester);

      expect(find.text('Trend Analysis'), findsOneWidget);
      expect(find.text('Haemoglobin (g/dL)'), findsOneWidget);
      expect(find.text('Available readings'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('synthetic-trend-notice')),
        findsOneWidget,
      );

      await tester.tap(find.text('Him'));
      await _pumpFrames(tester);

      expect(find.text('Semen Volume (mL)'), findsOneWidget);
      expect(find.text('2.3 mL'), findsOneWidget);
      expect(find.text('11.5 g/dL'), findsNothing);

      await tester.tap(find.text('Her'));
      await _pumpFrames(tester);
      await container
          .read(recordsProvider.notifier)
          .saveReport(_newHerReport(value: 12.0));
      await _pumpFrames(tester);

      expect(find.text('Available readings'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('12 g/dL'), findsOneWidget);
    },
  );

  testWidgets('empty and database-error states are explicit', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final emptyContainer = _container(_MemoryDatabase(const []));
    addTearDown(emptyContainer.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: emptyContainer,
        child: const MaterialApp(home: Scaffold(body: TrendsScreen())),
      ),
    );
    await _pumpFrames(tester);
    expect(find.byKey(const ValueKey('trend-empty-state')), findsOneWidget);

    final errorContainer = _container(_FailingDatabase());
    addTearDown(errorContainer.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: errorContainer,
        child: const MaterialApp(home: Scaffold(body: TrendsScreen())),
      ),
    );
    await _pumpFrames(tester);
    expect(find.byKey(const ValueKey('trend-error-state')), findsOneWidget);
  });

  testWidgets(
    'single reading chart stays visible and a point can be inspected',
    (tester) async {
      tester.view.physicalSize = const Size(420, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final points = [
        TrendChartPoint(
          date: DateTime.utc(2026, 12, 3),
          value: 1,
          isSynthetic: true,
        ),
        TrendChartPoint(
          date: DateTime.utc(2026, 12, 4),
          value: 2.3,
          isSynthetic: true,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                child: TrendLineChart(points: points, unit: 'mL'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Selected reading: 2.3 mL · 04/12/2026'), findsOneWidget);

      final chartRect = tester.getRect(
        find.byKey(const ValueKey('trend-line-chart-canvas')),
      );
      await tester.tapAt(Offset(chartRect.left + 54, chartRect.top + 179));
      await tester.pump();
      expect(find.text('Selected reading: 1 mL · 03/12/2026'), findsOneWidget);
    },
  );
}

ProviderContainer _container(DatabaseService database) {
  return ProviderContainer(
    overrides: [databaseServiceProvider.overrideWithValue(database)],
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

MedicalReport _newHerReport({required double value}) => _report(
  id: 'new-her-report-${value.toStringAsFixed(1)}',
  personId: 'primary_user',
  date: DateTime.utc(2026, 12, 11),
  reportProvenance: RecordProvenance.userVerified,
  resultProvenance: RecordProvenance.userVerified,
  value: value,
  unit: 'g/dL',
);

MedicalReport _report({
  required String id,
  required String personId,
  required DateTime date,
  required RecordProvenance reportProvenance,
  required RecordProvenance resultProvenance,
  double value = 10,
  String unit = 'g/dL',
}) {
  return MedicalReport(
    id: id,
    personId: personId,
    reportDate: date,
    stage: personId == 'primary_user' ? 'pregnancy' : null,
    trimester: personId == 'primary_user' ? 2 : null,
    pregnancyWeek: personId == 'primary_user' ? 28 : null,
    sourceName: '$id.pdf',
    provenance: reportProvenance,
    results: [
      ReportTestResult(
        id: '${id}_result',
        testNameStd: 'Hemoglobin',
        value: value,
        unit: unit,
        status: VerificationStatus.confirmed,
        provenance: resultProvenance,
      ),
    ],
  );
}

LocalDatabaseService _openDatabase(String path) {
  return LocalDatabaseService(
    databasePath: path,
    databaseOpener: (databasePath, options) =>
        databaseFactoryFfi.openDatabase(databasePath, options: options),
  );
}

class _MemoryDatabase implements DatabaseService {
  _MemoryDatabase(Iterable<MedicalReport> initialReports)
    : _reports = List.of(initialReports);

  final List<MedicalReport> _reports;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> saveReport(MedicalReport report) async {
    _reports.add(report);
  }

  @override
  Future<void> seedReportsOnce(
    String seedKey,
    List<MedicalReport> reports,
  ) async {
    if (_reports.isEmpty) _reports.addAll(reports);
  }

  @override
  Future<List<MedicalReport>> getReportsByPerson(String personId) async =>
      _reports.where((report) => report.personId == personId).toList();

  @override
  Future<List<MedicalReport>> getAllReports() async => List.of(_reports);

  @override
  Future<List<VerifiedResult>> getAllVerifiedResults() async => _reports
      .expand((report) => report.toVerifiedResults())
      .toList(growable: false);

  @override
  Future<void> close() async {}
}

class _CountingDatabase implements DatabaseService {
  _CountingDatabase(this._inner);

  final DatabaseService _inner;
  final Map<String, int> reads = {};

  @override
  Future<void> initialize() => _inner.initialize();

  @override
  Future<void> saveReport(MedicalReport report) => _inner.saveReport(report);

  @override
  Future<void> seedReportsOnce(String seedKey, List<MedicalReport> reports) =>
      _inner.seedReportsOnce(seedKey, reports);

  @override
  Future<List<MedicalReport>> getReportsByPerson(String personId) {
    reads.update(personId, (value) => value + 1, ifAbsent: () => 1);
    return _inner.getReportsByPerson(personId);
  }

  @override
  Future<List<MedicalReport>> getAllReports() => _inner.getAllReports();

  @override
  Future<List<VerifiedResult>> getAllVerifiedResults() =>
      _inner.getAllVerifiedResults();

  @override
  Future<void> close() => _inner.close();
}

class _FailingDatabase implements DatabaseService {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> saveReport(MedicalReport report) async {}

  @override
  Future<void> seedReportsOnce(
    String seedKey,
    List<MedicalReport> reports,
  ) async {}

  @override
  Future<List<MedicalReport>> getReportsByPerson(String personId) async {
    throw StateError('Test database read failure');
  }

  @override
  Future<List<MedicalReport>> getAllReports() async => [];

  @override
  Future<List<VerifiedResult>> getAllVerifiedResults() async => [];

  @override
  Future<void> close() async {}
}
