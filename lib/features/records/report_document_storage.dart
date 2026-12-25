import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef ReportSupportDirectoryProvider = Future<Directory> Function();

class ReportDocumentStorage {
  const ReportDocumentStorage({this.supportDirectoryProvider});

  final ReportSupportDirectoryProvider? supportDirectoryProvider;

  Future<String> save({
    required String reportId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(reportId)) {
      throw const ReportDocumentStorageException(
        'The report identifier is not valid for local document storage.',
      );
    }
    if (bytes.isEmpty) {
      throw const ReportDocumentStorageException(
        'The selected original document is empty.',
      );
    }

    final extension = p.extension(fileName).toLowerCase();
    if (!const {'.jpg', '.jpeg', '.png', '.webp', '.pdf'}.contains(extension)) {
      throw ReportDocumentStorageException(
        'The selected document type ($extension) cannot be stored.',
      );
    }

    final supportDirectory = await _supportDirectory();

    final relativePath = p.join(
      'session_report_documents',
      reportId,
      'original$extension',
    );
    final destination = File(p.join(supportDirectory.path, relativePath));
    try {
      await destination.parent.create(recursive: true);
      await destination.writeAsBytes(bytes, flush: true);
      return relativePath;
    } on FileSystemException catch (error) {
      throw ReportDocumentStorageException(
        'Could not save the original report locally: ${error.message}',
      );
    }
  }

  Future<File> resolve(String relativePath) async {
    final normalized = p.normalize(relativePath);
    if (p.isAbsolute(normalized) ||
        normalized == '..' ||
        normalized.startsWith('..${p.separator}')) {
      throw const ReportDocumentStorageException(
        'The saved document reference is not a valid local path.',
      );
    }

    final supportDirectory = await _supportDirectory();
    return File(p.join(supportDirectory.path, normalized));
  }

  Future<Directory> _supportDirectory() async {
    try {
      return await (supportDirectoryProvider ??
          getApplicationSupportDirectory)();
    } on MissingPlatformDirectoryException catch (error) {
      throw ReportDocumentStorageException(
        'Could not access private app storage: ${error.message}',
      );
    } on PlatformException catch (error) {
      throw ReportDocumentStorageException(
        'Could not access private app storage: '
        '${error.message ?? error.code}',
      );
    } on MissingPluginException {
      throw const ReportDocumentStorageException(
        'Private app storage is unavailable on this platform.',
      );
    } on FileSystemException catch (error) {
      throw ReportDocumentStorageException(
        'Could not access private app storage: ${error.message}',
      );
    }
  }

  Future<void> delete(String relativePath) async {
    final file = await resolve(relativePath);
    try {
      if (await file.exists()) await file.delete();
      final directory = file.parent;
      if (await directory.exists() && await directory.list().isEmpty) {
        await directory.delete();
      }
    } on FileSystemException catch (error) {
      throw ReportDocumentStorageException(
        'Could not remove an unsaved report document: ${error.message}',
      );
    }
  }

  Future<void> clearSessionDocuments() async {
    final supportDirectory = await _supportDirectory();
    final sessionDirectory = Directory(
      p.join(supportDirectory.path, 'session_report_documents'),
    );
    try {
      if (await sessionDirectory.exists()) {
        await sessionDirectory.delete(recursive: true);
      }
    } on FileSystemException catch (error) {
      throw ReportDocumentStorageException(
        'Could not clear previous session documents: ${error.message}',
      );
    }
  }
}

class ReportDocumentStorageException implements Exception {
  const ReportDocumentStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}
