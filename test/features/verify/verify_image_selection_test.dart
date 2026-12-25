import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:prenest/app/providers.dart';
import 'package:prenest/core/contracts/extraction_service.dart';
import 'package:prenest/core/data/local_database_service.dart';
import 'package:prenest/core/models/extracted_field.dart';
import 'package:prenest/features/reports/capture/capture_quality_check_service.dart';
import 'package:prenest/features/reports/capture/document_scanner_service.dart';
import 'package:prenest/features/reports/capture/scan_screen.dart';
import 'package:prenest/features/records/report_document_storage.dart';
import 'package:prenest/features/records/records_provider.dart';
import 'package:prenest/features/verify/verify_controller.dart';
import 'package:prenest/features/verify/verify_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  final imageBytes = Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/pWQAAAAASUVORK5CYII=',
    ),
  );
  late Directory directory;
  late Directory supportDirectory;
  late LocalDatabaseService database;
  late ProviderContainer container;
  late GoRouter router;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('scan_workflow_test_');
    supportDirectory = Directory(p.join(directory.path, 'support'));
    database = LocalDatabaseService(
      databasePath: p.join(directory.path, 'reports.db'),
      databaseOpener: (databasePath, options) =>
          databaseFactoryFfi.openDatabase(databasePath, options: options),
    );
    await database.initialize();
  });

  tearDown(() async {
    router.dispose();
    container.dispose();
    await database.close();
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  Future<void> pumpWorkflow(
    WidgetTester tester, {
    required DocumentScannerService scanner,
    required ExtractionService extractor,
    required GalleryDocumentPicker galleryPicker,
    PdfPageRasterizer? pdfPageRasterizer,
    PdfEmbeddedTextReader? pdfEmbeddedTextReader,
  }) async {
    container = ProviderContainer(
      overrides: [
        databaseServiceProvider.overrideWithValue(database),
        initialVerifiedResultsProvider.overrideWithValue(const []),
        documentScannerServiceProvider.overrideWithValue(scanner),
        extractionServiceProvider.overrideWithValue(extractor),
        reportDocumentStorageProvider.overrideWithValue(
          const _FastDocumentStorage(),
        ),
      ],
    );
    router = GoRouter(
      initialLocation: '/scan',
      routes: [
        GoRoute(
          path: '/scan',
          builder: (context, state) => Scaffold(
            body: ScanScreen(
              returnSelectionToCaller: state.extra == true,
              galleryPicker: galleryPicker,
              supportDirectoryProvider: () async => supportDirectory,
              fileReader: (file) async =>
                  Uint8List.fromList(file.readAsBytesSync()),
              fileWriter: (file, bytes) async {
                file.writeAsBytesSync(bytes, flush: true);
              },
              directoryCreator: (directory) async {
                directory.createSync(recursive: true);
                return directory;
              },
              pdfPageRasterizer: pdfPageRasterizer,
              pdfEmbeddedTextReader: pdfEmbeddedTextReader,
            ),
          ),
        ),
        GoRoute(
          path: '/verify',
          builder: (context, state) => Scaffold(
            body: VerifyScreen(
              initialDocument: state.extra is SelectedReportDocument
                  ? state.extra! as SelectedReportDocument
                  : null,
            ),
          ),
        ),
        GoRoute(
          path: '/reports',
          builder: (context, state) =>
              const Scaffold(body: Text('Saved Reports')),
        ),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'camera scan passes its capture into the same review session and saves',
    (tester) async {
      final captureDirectory = Directory(p.join(directory.path, 'captured'));
      captureDirectory.createSync(recursive: true);
      final captureFile = File(
        p.join(captureDirectory.path, 'camera-report.png'),
      )..writeAsBytesSync(imageBytes);
      final scanner = _FakeDocumentScannerService(
        DocumentScanResult(
          images: [captureFile],
          qualityResult: CaptureQualityResult(
            imageFile: captureFile,
            checks: const CaptureQualityChecks(
              fileExists: true,
              imageDecodable: true,
              dimensionsValid: false,
            ),
            metrics: null,
            failureReasons: const ['The image is too small.'],
          ),
        ),
      );
      final extractor = _RecordingExtractionService();
      await pumpWorkflow(
        tester,
        scanner: scanner,
        extractor: extractor,
        galleryPicker: () async => const [],
      );

      await tester.tap(find.byKey(const ValueKey('scan-camera-option')));
      await _settleAsync(tester);

      expect(scanner.callCount, 1);
      final scanError = tester
          .widgetList<Text>(find.byKey(const ValueKey('scan-error-message')))
          .map((text) => text.data)
          .join();
      final spinnerCount = find
          .byType(CircularProgressIndicator)
          .evaluate()
          .length;
      expect(
        router.routeInformationProvider.value.uri.path,
        '/verify',
        reason: '$scanError spinners=$spinnerCount',
      );
      expect(scanner.callCount, 1);
      expect(scanner.lastGalleryImport, isFalse);
      expect(find.text('camera-report.png'), findsOneWidget);
      expect(
        find.textContaining('Image quality may affect OCR'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('verify-report-preview')),
        findsOneWidget,
      );
      expect(extractor.paths, [captureFile.path]);
      expect(extractor.bytes.single, imageBytes);
      expect(
        find.byKey(const ValueKey('verified-test-value-cbc_hb')),
        findsOneWidget,
      );

      final selectionId = container.read(verifyControllerProvider).selectionId;
      router.go('/verify');
      await tester.pumpAndSettle();
      expect(find.text('camera-report.png'), findsOneWidget);
      expect(container.read(verifyControllerProvider).selectionId, selectionId);
      expect(extractor.paths, hasLength(1));

      await tester.tap(find.byKey(const ValueKey('confirm-save-report')));
      await _settleAsync(tester);
      final saved = await tester.runAsync(database.getAllReports);
      expect(saved, hasLength(1));
      expect(saved!.single.sourceName, 'camera-report.png');
    },
  );

  testWidgets('gallery extraction shows editable results in Verify', (
    tester,
  ) async {
    final extractor = _RecordingExtractionService();
    await pumpWorkflow(
      tester,
      scanner: _FakeDocumentScannerService(null),
      extractor: extractor,
      galleryPicker: () async => [
        _MemoryPlatformFile(
          'gallery-report.png',
          Uint8List.fromList(imageBytes),
        ),
      ],
    );

    await tester.tap(find.byKey(const ValueKey('scan-gallery-option')));
    await _settleAsync(tester);

    expect(find.text('gallery-report.png'), findsOneWidget);
    expect(find.text('Extracted'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('verified-test-value-cbc_hb')),
          )
          .controller!
          .text,
      '11.7',
    );
    expect(
      container.read(verifyControllerProvider).selectedImageBytes,
      imageBytes,
    );
    expect(extractor.paths, hasLength(1));
  });

  testWidgets(
    'Replace Document returns a new capture to the existing Verify route',
    (tester) async {
      final captureDirectory = Directory(p.join(directory.path, 'captured'));
      captureDirectory.createSync(recursive: true);
      final captureFile = File(
        p.join(captureDirectory.path, 'camera-report.png'),
      )..writeAsBytesSync(imageBytes);
      final scanner = _FakeDocumentScannerService(
        DocumentScanResult(images: [captureFile]),
      );
      final extractor = _RecordingExtractionService();
      await pumpWorkflow(
        tester,
        scanner: scanner,
        extractor: extractor,
        galleryPicker: () async => [
          _MemoryPlatformFile(
            'first-report.png',
            Uint8List.fromList(imageBytes),
          ),
        ],
      );

      await tester.tap(find.byKey(const ValueKey('scan-gallery-option')));
      await _settleAsync(tester);
      expect(find.text('first-report.png'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('replace-report-button')));
      await tester.pumpAndSettle();
      expect(find.byType(ScanScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scan-camera-option')));
      await _settleAsync(tester);

      expect(find.byType(VerifyScreen), findsOneWidget);
      expect(find.text('camera-report.png'), findsOneWidget);
      expect(extractor.paths, hasLength(2));
      expect(scanner.callCount, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'gallery image is handed through navigation and OCR failure retains it',
    (tester) async {
      final extractor = _RecordingExtractionService(fail: true);
      await pumpWorkflow(
        tester,
        scanner: _FakeDocumentScannerService(null),
        extractor: extractor,
        galleryPicker: () async => [
          _MemoryPlatformFile(
            'gallery-report.png',
            Uint8List.fromList(imageBytes),
          ),
        ],
      );

      await tester.tap(find.byKey(const ValueKey('scan-gallery-option')));
      await _settleAsync(tester);

      expect(router.routeInformationProvider.value.uri.path, '/verify');
      expect(find.text('gallery-report.png'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('verify-report-preview')),
        findsOneWidget,
      );
      expect(extractor.bytes.single, imageBytes);
      expect(extractor.paths.single, contains('original.png'));
      expect(find.text('Retry Extraction'), findsOneWidget);
      expect(find.byKey(const ValueKey('confirm-save-report')), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('confirm-save-report')),
            )
            .onPressed,
        isNull,
      );
      expect(await tester.runAsync(database.getAllReports), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('gallery PDF remains original while its page reaches OCR', (
    tester,
  ) async {
    final pdfBytes = Uint8List.fromList(
      File(
        p.join(
          Directory.current.path,
          'assets',
          'demo_reports',
          'reports',
          'Female_Antenatal_01_CBC.pdf',
        ),
      ).readAsBytesSync(),
    );
    final extractor = _RecordingExtractionService();
    await pumpWorkflow(
      tester,
      scanner: _FakeDocumentScannerService(null),
      extractor: extractor,
      galleryPicker: () async => [
        _MemoryPlatformFile('cbc-report.pdf', pdfBytes),
      ],
      pdfEmbeddedTextReader: (_) async => '',
      pdfPageRasterizer: (_) async => Uint8List.fromList(imageBytes),
    );

    await tester.tap(find.byKey(const ValueKey('scan-gallery-option')));
    await _settleAsync(tester);

    expect(find.text('cbc-report.pdf'), findsOneWidget);
    expect(find.byKey(const ValueKey('verify-report-preview')), findsOneWidget);
    expect(
      container.read(verifyControllerProvider).selectedImageBytes,
      pdfBytes,
    );
    expect(
      container.read(verifyControllerProvider).captureQualityWarning,
      isNull,
    );
    expect(find.textContaining('Image quality may affect OCR'), findsNothing);
    expect(extractor.bytes.single, imageBytes);
    expect(extractor.paths.single, endsWith('ocr-page-1.png'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('PDF embedded lab text is sent to parsing before raster OCR', (
    tester,
  ) async {
    const pdfText = 'Report date 2026-12-20\nHemoglobin 12.6 g/dL';
    final pdfBytes = Uint8List.fromList([37, 80, 68, 70]);
    var rasterizerCalls = 0;
    final extractor = _RecordingExtractionService();
    await pumpWorkflow(
      tester,
      scanner: _FakeDocumentScannerService(null),
      extractor: extractor,
      galleryPicker: () async => [
        _MemoryPlatformFile('digital-report.pdf', pdfBytes),
      ],
      pdfEmbeddedTextReader: (_) async => pdfText,
      pdfPageRasterizer: (_) async {
        rasterizerCalls++;
        return Uint8List.fromList(imageBytes);
      },
    );

    await tester.tap(find.byKey(const ValueKey('scan-gallery-option')));
    await _settleAsync(tester);

    expect(rasterizerCalls, 0);
    expect(extractor.paths.single, endsWith('embedded-report-text.txt'));
    expect(String.fromCharCodes(extractor.bytes.single), pdfText);
    expect(
      container.read(verifyControllerProvider).selectedImageBytes,
      pdfBytes,
    );
    expect(
      container.read(verifyControllerProvider).captureQualityWarning,
      isNull,
    );
    expect(find.textContaining('Image quality may affect OCR'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('gallery picker cancellation creates no report or review route', (
    tester,
  ) async {
    final scanner = _FakeDocumentScannerService(null);
    await pumpWorkflow(
      tester,
      scanner: scanner,
      extractor: _RecordingExtractionService(),
      galleryPicker: () async => const [],
    );

    await tester.tap(find.byKey(const ValueKey('scan-gallery-option')));
    await _settleAsync(tester);

    expect(find.byType(VerifyScreen), findsNothing);
    expect(await tester.runAsync(database.getAllReports), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('camera scanner cancellation does not navigate or save', (
    tester,
  ) async {
    final scanner = _FakeDocumentScannerService(null);
    await pumpWorkflow(
      tester,
      scanner: scanner,
      extractor: _RecordingExtractionService(),
      galleryPicker: () async => const [],
    );

    await tester.tap(find.byKey(const ValueKey('scan-camera-option')));
    await _settleAsync(tester);

    expect(scanner.callCount, 1);
    expect(find.byType(VerifyScreen), findsNothing);
    expect(find.text('Scanning was cancelled.'), findsOneWidget);
    expect(await tester.runAsync(database.getAllReports), isEmpty);
  });
}

Future<void> _settleAsync(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  for (var frame = 0; frame < 5; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _FakeDocumentScannerService extends DocumentScannerService {
  _FakeDocumentScannerService(this.result);

  final DocumentScanResult? result;
  int callCount = 0;
  bool? lastGalleryImport;

  @override
  Future<DocumentScanResult?> scanDocument({
    bool isGalleryImport = false,
  }) async {
    callCount++;
    lastGalleryImport = isGalleryImport;
    return result;
  }
}

class _RecordingExtractionService implements ExtractionService {
  _RecordingExtractionService({this.fail = false});

  final bool fail;
  final paths = <String>[];
  final bytes = <List<int>>[];

  @override
  Future<List<ExtractedField>> extract(File image) async {
    paths.add(image.path);
    bytes.add(image.readAsBytesSync());
    if (fail) throw StateError('OCR test failure');
    return [
      ExtractedField(
        id: 'cbc_hb',
        testNameRaw: 'Haemoglobin',
        testNameStd: 'Hemoglobin',
        value: 11.7,
        unit: 'g/dL',
        date: DateTime.utc(2026, 12, 10),
        stage: null,
        trimester: null,
        pregnancyWeek: null,
        printedRange: null,
        confidence: 0.96,
        status: ExtractionStatus.auto,
        bbox: null,
      ),
    ];
  }
}

final class _MemoryPlatformFile extends PlatformFile {
  _MemoryPlatformFile(this.name, this._bytes);

  @override
  final String name;

  final Uint8List _bytes;

  @override
  Uri get uri => Uri.dataFromBytes(_bytes);

  @override
  int? lengthSync() => _bytes.length;

  @override
  Future<int?> length() async => _bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => _bytes;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(_bytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FastDocumentStorage extends ReportDocumentStorage {
  const _FastDocumentStorage();

  @override
  Future<String> save({
    required String reportId,
    required String fileName,
    required Uint8List bytes,
  }) async => p.join('report_documents', reportId, 'original.png');
}
