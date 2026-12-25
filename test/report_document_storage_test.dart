import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/features/records/report_document_storage.dart';

void main() {
  late Directory supportDirectory;

  setUp(() async {
    final temporary = await Directory.systemTemp.createTemp(
      'report_document_storage_test_',
    );
    supportDirectory = Directory(
      '${temporary.path}${Platform.pathSeparator}support',
    );
  });

  tearDown(() async {
    final root = supportDirectory.parent;
    if (await root.exists()) await root.delete(recursive: true);
  });

  test(
    'session original remains resolvable by a new storage instance',
    () async {
      final bytes = Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]);
      final first = ReportDocumentStorage(
        supportDirectoryProvider: () async => supportDirectory,
      );
      final relativePath = await first.save(
        reportId: 'report_123',
        fileName: 'cbc-photo.png',
        bytes: bytes,
      );

      final afterRestart = ReportDocumentStorage(
        supportDirectoryProvider: () async => supportDirectory,
      );
      final savedFile = await afterRestart.resolve(relativePath);
      expect(await savedFile.exists(), isTrue);
      expect(await savedFile.readAsBytes(), bytes);
    },
  );

  test(
    'clears session documents without removing saved user documents',
    () async {
      final storage = ReportDocumentStorage(
        supportDirectoryProvider: () async => supportDirectory,
      );
      final sessionPath = await storage.save(
        reportId: 'session_report',
        fileName: 'new-report.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
      );
      final savedUserDocument = File(
        '${supportDirectory.path}${Platform.pathSeparator}'
        'report_documents${Platform.pathSeparator}saved_report'
        '${Platform.pathSeparator}original.pdf',
      );
      await savedUserDocument.parent.create(recursive: true);
      await savedUserDocument.writeAsBytes([4, 5, 6]);

      await storage.clearSessionDocuments();

      expect(await (await storage.resolve(sessionPath)).exists(), isFalse);
      expect(await savedUserDocument.exists(), isTrue);
    },
  );

  test('rejects references that escape app-private storage', () async {
    final storage = ReportDocumentStorage(
      supportDirectoryProvider: () async => supportDirectory,
    );

    await expectLater(
      storage.resolve('..${Platform.pathSeparator}outside.png'),
      throwsA(isA<ReportDocumentStorageException>()),
    );
  });
}
