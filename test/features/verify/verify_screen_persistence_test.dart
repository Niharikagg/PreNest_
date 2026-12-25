import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:prenest/app/theme.dart';
import 'package:prenest/app/providers.dart';
import 'package:prenest/core/contracts/extraction_service.dart';
import 'package:prenest/core/data/local_database_service.dart';
import 'package:prenest/core/models/extracted_field.dart';
import 'package:prenest/core/models/verified_result.dart';
import 'package:prenest/features/profile/profile_provider.dart';
import 'package:prenest/features/records/report_document_storage.dart';
import 'package:prenest/features/records/records_provider.dart';
import 'package:prenest/features/verify/verify_controller.dart';
import 'package:prenest/features/verify/verify_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late LocalDatabaseService database;
  late ProviderContainer container;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('verify_screen_test_');
    final path = p.join(directory.path, 'reports.db');
    database = LocalDatabaseService(
      databasePath: path,
      databaseOpener: (databasePath, options) =>
          databaseFactoryFfi.openDatabase(databasePath, options: options),
    );
    await database.initialize();
  });

  tearDown(() async {
    container.dispose();
    await database.close();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  testWidgets(
    'manual value, date, and pregnancy metadata corrections persist',
    (tester) async {
      _setLargeTestView(tester);
      container = _container(
        database,
        _FixedExtractionService([_field(date: DateTime.utc(2026, 9, 3))]),
        storage: const _TestReportDocumentStorage(),
      );
      await _pumpScreen(tester, container);
      await _extract(container);
      await _pumpFrames(tester);

      await tester.enterText(
        find.byKey(const ValueKey('verified-report-date')),
        '2026-09-04',
      );
      await tester.enterText(
        find.byKey(const ValueKey('verified-report-trimester')),
        '2',
      );
      await tester.enterText(
        find.byKey(const ValueKey('verified-report-week')),
        '16',
      );
      await tester.enterText(
        find.byKey(const ValueKey('verified-test-value-field_hb')),
        '11.8',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await _pumpFrames(tester);
      await tester.tap(find.byKey(const ValueKey('confirm-save-report')));
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('confirm-save-report')),
            )
            .onPressed,
        isNotNull,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await _pumpFrames(tester);

      final reports = await tester.runAsync(database.getAllReports);
      final snackbars = tester
          .widgetList<SnackBar>(find.byType(SnackBar))
          .map((snackBar) => (snackBar.content as Text).data)
          .toList();
      expect(reports, hasLength(1), reason: 'SnackBars: $snackbars');
      final report = reports!.single;
      expect(report.reportDate, DateTime.utc(2026, 9, 4));
      expect(report.stage, 'pregnancy');
      expect(report.trimester, 2);
      expect(report.pregnancyWeek, 16);
      expect(report.provenance, RecordProvenance.userVerified);
      expect(report.results.single.value, 11.8);
      expect(report.results.single.status, VerificationStatus.corrected);
      expect(report.results.single.provenance, RecordProvenance.userVerified);
      expect(report.originalDocumentPath, isNotNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('missing date requires manual review and saves no report', (
    tester,
  ) async {
    _setLargeTestView(tester);
    container = _container(
      database,
      _FixedExtractionService([_field(date: null)]),
    );
    await _pumpScreen(tester, container);
    await _extract(container);
    await _pumpFrames(tester);

    expect(find.byKey(const ValueKey('verified-report-date')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-save-report')));
    await _pumpFrames(tester);

    expect(
      find.text('Enter the date printed on the report (YYYY-MM-DD).'),
      findsOneWidget,
    );
    expect(await tester.runAsync(database.getAllReports), isEmpty);
    expect(await tester.runAsync(database.getAllVerifiedResults), isEmpty);
  });

  testWidgets(
    'internal sample fields are visibly identified and cannot be saved',
    (tester) async {
      _setLargeTestView(tester);
      container = _container(database, _FixedExtractionService(const []));
      await container
          .read(verifyControllerProvider.notifier)
          .loadSampleReport();
      await _pumpScreen(tester, container);
      await _pumpFrames(tester);

      expect(
        find.text('Sample data only. It cannot be saved as a scanned report.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('confirm-save-report')),
            )
            .onPressed,
        isNull,
      );

      expect(await tester.runAsync(database.getAllReports), isEmpty);
      expect(await tester.runAsync(database.getAllVerifiedResults), isEmpty);
    },
  );

  testWidgets(
    'empty review links to the unified scan screen and has no sample results',
    (tester) async {
      _setNarrowTestView(tester);
      container = _container(database, _FixedExtractionService(const []));
      await _pumpNarrowScreen(tester, container);

      expect(find.text('Review Your Report'), findsOneWidget);
      expect(find.text('Her'), findsWidgets);
      expect(find.text('Open Scan Options'), findsOneWidget);
      expect(find.text('Scan document'), findsNothing);
      expect(find.text('Take a photo'), findsNothing);
      expect(find.text('Choose from gallery'), findsNothing);
      expect(find.text('Demo Sample'), findsNothing);
      expect(find.text('Sample results'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('confirm-save-report')),
            )
            .onPressed,
        isNull,
      );
      _expectConfirmationAboveNavigation(tester);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('female CBC results fit a narrow screen and remain editable', (
    tester,
  ) async {
    _setNarrowTestView(tester);
    container = _container(
      database,
      _FixedExtractionService([
        _field(
          id: 'cbc_hb',
          testNameRaw: 'Haemoglobin',
          testNameStd: 'Hemoglobin',
          value: 11.6,
          unit: 'g/dL',
          date: DateTime.utc(2026, 9, 3),
        ),
        _field(
          id: 'cbc_wbc',
          testNameRaw: 'Total WBC Count',
          testNameStd: 'WBC Count',
          value: 8.4,
          unit: '×10³/µL',
          date: DateTime.utc(2026, 9, 3),
        ),
        _field(
          id: 'cbc_platelets',
          testNameRaw: 'Platelet Count',
          testNameStd: 'Platelet Count',
          value: 242,
          unit: '×10³/µL',
          date: DateTime.utc(2026, 9, 3),
        ),
      ]),
    );
    await _pumpNarrowScreen(tester, container);
    await _extract(container);
    await _pumpFrames(tester);

    expect(find.text('CBC'), findsOneWidget);
    expect(find.text('Extracted'), findsNWidgets(3));
    expect(
      find.byKey(const ValueKey('verified-test-value-cbc_hb')),
      findsOneWidget,
    );
    expect(find.text('Not extracted'), findsNothing);
    expect(find.text('test-report.png'), findsOneWidget);
    expect(find.byKey(const ValueKey('replace-report-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('verify-camera')), findsNothing);
    expect(find.byKey(const ValueKey('verify-gallery')), findsNothing);
    await tester.ensureVisible(find.text('Expand preview'));
    await tester.tap(find.text('Expand preview'));
    await tester.pumpAndSettle();
    expect(find.text('Show less'), findsOneWidget);
    _expectConfirmationAboveNavigation(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'male semen results fit a narrow screen without mixing profiles',
    (tester) async {
      _setNarrowTestView(tester);
      container = _container(
        database,
        _FixedExtractionService([
          _field(
            id: 'semen_volume',
            testNameRaw: 'Semen Volume',
            testNameStd: 'Semen Volume',
            value: 2.4,
            unit: 'mL',
            date: DateTime.utc(2026, 11, 13),
            stage: null,
            trimester: null,
            pregnancyWeek: null,
          ),
          _field(
            id: 'semen_concentration',
            testNameRaw: 'Sperm Concentration',
            testNameStd: 'Sperm Concentration',
            value: 42,
            unit: 'million/mL',
            date: DateTime.utc(2026, 11, 13),
            stage: null,
            trimester: null,
            pregnancyWeek: null,
          ),
          _field(
            id: 'semen_progressive',
            testNameRaw: 'Progressive Motility',
            testNameStd: 'Progressive Motility',
            value: 48,
            unit: '%',
            date: DateTime.utc(2026, 11, 13),
            stage: null,
            trimester: null,
            pregnancyWeek: null,
          ),
          _field(
            id: 'semen_total',
            testNameRaw: 'Total Motility',
            testNameStd: 'Total Motility',
            value: 62,
            unit: '%',
            date: DateTime.utc(2026, 11, 13),
            stage: null,
            trimester: null,
            pregnancyWeek: null,
          ),
        ]),
      );
      container.read(coupleProvider.notifier).switchPartner('secondary_user');
      await _pumpNarrowScreen(tester, container);
      await _extract(container);
      await _pumpFrames(tester);

      expect(find.text('Him'), findsWidgets);
      expect(find.text('Semen analysis'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('verified-test-name-semen_volume')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('verified-test-name-semen_progressive')),
        findsOneWidget,
      );
      expect(find.text('Pregnancy context'), findsNothing);
      _expectConfirmationAboveNavigation(tester);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'missing date and uncertain values block saving with clear errors',
    (tester) async {
      _setNarrowTestView(tester);
      container = _container(
        database,
        _FixedExtractionService([
          _field(
            id: 'uncertain_hb',
            testNameRaw: 'Haemoglobin',
            testNameStd: 'Hemoglobin',
            value: null,
            unit: null,
            date: null,
            confidence: 0.42,
            status: ExtractionStatus.needsReview,
          ),
        ]),
      );
      await _pumpNarrowScreen(tester, container);
      await _extract(container);
      await _pumpFrames(tester);

      expect(find.text('Missing information'), findsOneWidget);
      expect(find.text('Not extracted'), findsNWidgets(2));
      expect(find.textContaining('OCR confidence: 42%'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('confirm-save-report')));
      await _pumpFrames(tester);

      expect(
        find.text('Enter the date printed on the report (YYYY-MM-DD).'),
        findsOneWidget,
      );
      expect(find.text('Enter a value from the report.'), findsOneWidget);
      expect(await tester.runAsync(database.getAllReports), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}

void _setLargeTestView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void _setNarrowTestView(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

ProviderContainer _container(
  LocalDatabaseService database,
  ExtractionService extractionService, {
  ReportDocumentStorage? storage,
}) {
  return ProviderContainer(
    overrides: [
      databaseServiceProvider.overrideWithValue(database),
      initialVerifiedResultsProvider.overrideWithValue(const []),
      extractionServiceProvider.overrideWithValue(extractionService),
      if (storage != null)
        reportDocumentStorageProvider.overrideWithValue(storage),
    ],
  );
}

Future<void> _pumpScreen(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(body: VerifyScreen(onReportSaved: () {})),
      ),
    ),
  );
  await _pumpFrames(tester);
}

Future<void> _pumpNarrowScreen(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          appBar: AppBar(title: const Text('PreNest')),
          body: VerifyScreen(onReportSaved: () {}),
          bottomNavigationBar: NavigationBar(
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.folder_outlined),
                label: 'Reports',
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await _pumpFrames(tester);
}

void _expectConfirmationAboveNavigation(WidgetTester tester) {
  final action = tester.getRect(
    find.byKey(const ValueKey('confirm-save-report')),
  );
  final navigation = tester.getRect(find.byType(NavigationBar));
  expect(action.bottom, lessThanOrEqualTo(navigation.top));
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _extract(ProviderContainer container) async {
  await container
      .read(verifyControllerProvider.notifier)
      .extractFromImage(
        path: 'test-report.png',
        bytes: Uint8List.fromList(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/pWQAAAAASUVORK5CYII=',
          ),
        ),
      );
}

ExtractedField _field({
  String id = 'field_hb',
  String testNameRaw = 'Haemoglobin',
  String? testNameStd = 'Hemoglobin',
  double? value = 11.6,
  String? unit = 'g/dL',
  required DateTime? date,
  String? stage = 'pregnancy',
  int? trimester = 2,
  int? pregnancyWeek = 15,
  double confidence = 0.9,
  ExtractionStatus status = ExtractionStatus.auto,
}) {
  return ExtractedField(
    id: id,
    testNameRaw: testNameRaw,
    testNameStd: testNameStd,
    value: value,
    unit: unit,
    date: date,
    stage: stage,
    trimester: trimester,
    pregnancyWeek: pregnancyWeek,
    printedRange: null,
    confidence: confidence,
    status: status,
    bbox: null,
  );
}

class _FixedExtractionService implements ExtractionService {
  const _FixedExtractionService(this.fields);

  final List<ExtractedField> fields;

  @override
  Future<List<ExtractedField>> extract(File image) async => fields;
}

class _TestReportDocumentStorage extends ReportDocumentStorage {
  const _TestReportDocumentStorage();

  @override
  Future<String> save({
    required String reportId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    return p.join('report_documents', reportId, 'original.png');
  }
}
