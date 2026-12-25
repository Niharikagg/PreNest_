import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';

import 'capture_quality_check_service.dart';
import 'report_scan_storage.dart';

class DocumentScannerService {
  const DocumentScannerService({
    this.storage = const ReportScanStorage(),
    this.qualityChecker = const CaptureQualityCheckService(),
  });

  final ReportScanStorage storage;
  final CaptureQualityCheckService qualityChecker;

  Future<DocumentScanResult?> scanDocument({
    bool isGalleryImport = false,
  }) async {
    if (kIsWeb || !Platform.isAndroid) {
      throw const DocumentScannerException(
        'The ML Kit document scanner is only available on Android devices with Google Play services. Please use camera capture or gallery import instead.',
      );
    }

    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const {DocumentFormat.jpeg, DocumentFormat.pdf},
        pageLimit: 1,
        mode: ScannerMode.full,
        isGalleryImport: isGalleryImport,
      ),
    );

    try {
      final result = await scanner.scanDocument();
      final imageFiles = (result.images ?? const <String>[])
          .where((path) => path.isNotEmpty)
          .map(File.new)
          .toList(growable: false);
      final pdfPath = result.pdf?.uri;
      if (imageFiles.isEmpty && (pdfPath == null || pdfPath.isEmpty)) {
        return DocumentScanResult(
          images: const <File>[],
          pdfFile: null,
          pdfPageCount: null,
          qualityResult: null,
        );
      }

      final qualityResult = imageFiles.isEmpty
          ? null
          : await qualityChecker.check(imageFiles.first);
      if (qualityResult != null && !qualityResult.isAcceptable) {
        return DocumentScanResult(
          images: const <File>[],
          pdfFile: null,
          pdfPageCount: null,
          qualityResult: qualityResult,
        );
      }

      final storedScan = await storage.save(
        jpegSources: imageFiles,
        pdfSource: pdfPath == null || pdfPath.isEmpty ? null : File(pdfPath),
      );

      return DocumentScanResult(
        images: storedScan?.images ?? const <File>[],
        pdfFile: storedScan?.pdfFile,
        pdfPageCount: storedScan?.pdfFile == null
            ? null
            : result.pdf?.pageCount,
        qualityResult: qualityResult,
      );
    } on PlatformException catch (error, stackTrace) {
      debugPrint(
        '[DocumentScannerService] PlatformException(${error.code}): ${error.message}\n$stackTrace',
      );
      if (error.code == 'DocumentScanner' &&
          error.message == 'Operation cancelled') {
        return null;
      }
      throw DocumentScannerException(
        error.message ??
            'Document scanner failed (${error.code}). Ensure Google Play services is up to date, or use camera/gallery instead.',
      );
    } on MissingPluginException catch (error, stackTrace) {
      debugPrint(
        '[DocumentScannerService] MissingPluginException: $error\n$stackTrace',
      );
      throw const DocumentScannerException(
        'Document scanner is unavailable on this platform. Use camera/gallery instead.',
      );
    } on ReportScanStorageException catch (error, stackTrace) {
      debugPrint(
        '[DocumentScannerService] Storage error: ${error.message}\n$stackTrace',
      );
      throw DocumentScannerException(error.message);
    } on TypeError catch (error, stackTrace) {
      debugPrint(
        '[DocumentScannerService] Unexpected result type: $error\n$stackTrace',
      );
      throw const DocumentScannerException(
        'Document scanner returned an unexpected result.',
      );
    } finally {
      try {
        await scanner.close();
      } on PlatformException catch (error) {
        throw DocumentScannerException(
          error.message ?? 'Could not release the document scanner.',
        );
      } on MissingPluginException {
        throw const DocumentScannerException(
          'Document scanner is unavailable on this platform.',
        );
      }
    }
  }
}

class DocumentScanResult {
  DocumentScanResult({
    required List<File> images,
    this.pdfFile,
    this.pdfPageCount,
    this.qualityResult,
  }) : images = List<File>.unmodifiable(images);

  final List<File> images;
  final File? pdfFile;
  final int? pdfPageCount;
  final CaptureQualityResult? qualityResult;
}

class DocumentScannerException implements Exception {
  const DocumentScannerException(this.message);

  final String message;

  @override
  String toString() => message;
}
