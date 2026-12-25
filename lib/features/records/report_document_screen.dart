import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:printing/printing.dart';

import '../../core/models/medical_report.dart';
import '../../core/models/verified_result.dart';
import 'report_document_storage.dart';

class ReportDocumentScreen extends StatelessWidget {
  const ReportDocumentScreen({
    super.key,
    required this.report,
    this.documentStorage = const ReportDocumentStorage(),
  });

  final MedicalReport report;
  final ReportDocumentStorage documentStorage;

  @override
  Widget build(BuildContext context) {
    final fileName = report.sourceName ?? 'Original report';
    final isPdf = (report.originalDocumentPath ?? fileName)
        .toLowerCase()
        .endsWith('.pdf');

    return Scaffold(
      appBar: AppBar(
        title: Text(fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: FutureBuilder<Uint8List>(
        future: loadOriginalReportDocument(
          report,
          documentStorage: documentStorage,
        ),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'The original report could not be opened.\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final bytes = snapshot.requireData;
          if (isPdf) {
            return PdfPreview(
              build: (_) async => bytes,
              allowPrinting: false,
              allowSharing: false,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              useActions: false,
              maxPageWidth: 760,
              padding: const EdgeInsets.all(16),
              loadingWidget: const Center(child: CircularProgressIndicator()),
              onError: (context, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'PDF preview failed: $error',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }

          return Center(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Image.memory(
                bytes,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('The original image could not be displayed.'),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

Future<Uint8List> loadOriginalReportDocument(
  MedicalReport report, {
  ReportDocumentStorage documentStorage = const ReportDocumentStorage(),
}) async {
  final path = report.originalDocumentPath;
  if (path != null) {
    final file = await documentStorage.resolve(path);
    if (!await file.exists()) {
      throw FileSystemException(
        'The saved original report is no longer available.',
        file.path,
      );
    }
    return file.readAsBytes();
  }

  final sourceName = report.sourceName;
  if (report.provenance != RecordProvenance.syntheticDemo ||
      sourceName == null ||
      p.basename(sourceName) != sourceName) {
    throw const FileSystemException(
      'No original report document is available for this record.',
    );
  }

  final data = await rootBundle.load('assets/demo_reports/reports/$sourceName');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}
