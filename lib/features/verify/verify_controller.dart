import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/models/extracted_field.dart';
import '../../mocks/mock_extraction_service.dart';

@immutable
class VerifyState {
  final bool isLoading;
  final List<ExtractedField> fields;
  final Uint8List? selectedImageBytes;
  final String? selectedImagePath;
  final String? selectedImageName;
  final String? ocrImagePath;
  final String? selectionId;
  final String? stagingDirectory;
  final String? captureQualityWarning;
  final String? statusMessage;
  final ExtractionOrigin extractionOrigin;

  const VerifyState({
    this.isLoading = false,
    this.fields = const [],
    this.selectedImageBytes,
    this.selectedImagePath,
    this.selectedImageName,
    this.ocrImagePath,
    this.selectionId,
    this.stagingDirectory,
    this.captureQualityWarning,
    this.statusMessage,
    this.extractionOrigin = ExtractionOrigin.none,
  });

  bool get canSave =>
      extractionOrigin == ExtractionOrigin.mlKit && fields.isNotEmpty;

  VerifyState copyWith({
    bool? isLoading,
    List<ExtractedField>? fields,
    Uint8List? selectedImageBytes,
    String? selectedImagePath,
    String? selectedImageName,
    String? ocrImagePath,
    String? selectionId,
    String? stagingDirectory,
    String? captureQualityWarning,
    String? statusMessage,
    ExtractionOrigin? extractionOrigin,
    bool clearImage = false,
  }) {
    return VerifyState(
      isLoading: isLoading ?? this.isLoading,
      fields: fields ?? this.fields,
      selectedImageBytes: clearImage
          ? null
          : (selectedImageBytes ?? this.selectedImageBytes),
      selectedImagePath: clearImage
          ? null
          : (selectedImagePath ?? this.selectedImagePath),
      selectedImageName: clearImage
          ? null
          : (selectedImageName ?? this.selectedImageName),
      ocrImagePath: clearImage ? null : (ocrImagePath ?? this.ocrImagePath),
      selectionId: clearImage ? null : (selectionId ?? this.selectionId),
      stagingDirectory: clearImage
          ? null
          : (stagingDirectory ?? this.stagingDirectory),
      captureQualityWarning: clearImage
          ? null
          : (captureQualityWarning ?? this.captureQualityWarning),
      statusMessage: statusMessage ?? this.statusMessage,
      extractionOrigin: extractionOrigin ?? this.extractionOrigin,
    );
  }
}

enum ExtractionOrigin { none, mlKit, sample, failed }

class SelectedReportDocument {
  const SelectedReportDocument({
    required this.id,
    required this.path,
    required this.fileName,
    required this.bytes,
    required this.ocrImagePath,
    this.stagingDirectory,
    this.captureQualityWarning,
  });

  final String id;
  final String path;
  final String fileName;
  final Uint8List bytes;
  final String ocrImagePath;
  final String? stagingDirectory;
  final String? captureQualityWarning;
}

class VerifyController extends Notifier<VerifyState> {
  @override
  VerifyState build() {
    return const VerifyState(
      statusMessage: 'Select a report to begin verification.',
    );
  }

  Future<void> loadDocument(SelectedReportDocument document) async {
    if (state.selectionId == document.id) return;
    state = VerifyState(
      isLoading: true,
      selectedImagePath: document.path,
      selectedImageName: document.fileName,
      selectedImageBytes: document.bytes,
      ocrImagePath: document.ocrImagePath,
      selectionId: document.id,
      stagingDirectory: document.stagingDirectory,
      captureQualityWarning: document.captureQualityWarning,
      statusMessage: 'Preparing the selected report…',
    );
    await _extractSelectedDocument(document);
  }

  /// Extracts lab parameters from an image path and image bytes.
  ///
  /// Stores [bytes] and [path], sets loading state, and calls [ExtractionService].
  Future<void> extractFromImage({
    required String path,
    required Uint8List bytes,
    String? fileName,
  }) async {
    final selectedName = fileName ?? path.split(RegExp(r'[/\\]')).last;
    await loadDocument(
      SelectedReportDocument(
        id: 'image_${DateTime.now().microsecondsSinceEpoch}',
        path: path,
        fileName: selectedName,
        bytes: bytes,
        ocrImagePath: path,
      ),
    );
  }

  Future<void> retryExtraction() async {
    final current = state;
    final path = current.selectedImagePath;
    final fileName = current.selectedImageName;
    final bytes = current.selectedImageBytes;
    final ocrImagePath = current.ocrImagePath;
    final selectionId = current.selectionId;
    if (path == null ||
        fileName == null ||
        bytes == null ||
        ocrImagePath == null ||
        selectionId == null) {
      return;
    }

    await _extractSelectedDocument(
      SelectedReportDocument(
        id: selectionId,
        path: path,
        fileName: fileName,
        bytes: bytes,
        ocrImagePath: ocrImagePath,
        stagingDirectory: current.stagingDirectory,
        captureQualityWarning: current.captureQualityWarning,
      ),
    );
  }

  Future<void> _extractSelectedDocument(SelectedReportDocument document) async {
    state = state.copyWith(
      isLoading: true,
      fields: const [],
      selectedImageBytes: document.bytes,
      selectedImagePath: document.path,
      selectedImageName: document.fileName,
      ocrImagePath: document.ocrImagePath,
      selectionId: document.id,
      stagingDirectory: document.stagingDirectory,
      captureQualityWarning: document.captureQualityWarning,
      extractionOrigin: ExtractionOrigin.none,
      statusMessage: 'Extracting lab parameters from report…',
    );

    try {
      if (kIsWeb) {
        state = state.copyWith(
          isLoading: false,
          fields: const [],
          selectedImageBytes: document.bytes,
          selectedImagePath: document.path,
          selectedImageName: document.fileName,
          ocrImagePath: document.ocrImagePath,
          selectionId: document.id,
          stagingDirectory: document.stagingDirectory,
          extractionOrigin: ExtractionOrigin.failed,
          statusMessage: 'OCR is unavailable on this platform. No sample values were applied.',
        );
        return;
      }

      final useMock = ref.read(useMockExtractionProvider);
      final service = ref.read(extractionServiceProvider);
      final fields = await service.extract(File(document.ocrImagePath));
      state = state.copyWith(
        isLoading: false,
        fields: fields,
        selectedImageBytes: document.bytes,
        selectedImagePath: document.path,
        selectedImageName: document.fileName,
        ocrImagePath: document.ocrImagePath,
        selectionId: document.id,
        stagingDirectory: document.stagingDirectory,
        extractionOrigin: useMock
            ? ExtractionOrigin.sample
            : fields.isEmpty
            ? ExtractionOrigin.failed
            : ExtractionOrigin.mlKit,
        statusMessage: useMock
            ? 'Sample extraction applied. Sample values cannot be saved.'
            : fields.isEmpty
            ? 'No lab parameters were extracted. Review or rescan the report.'
            : 'Extracted ${fields.length} lab parameters',
      );
    } catch (e, stackTrace) {
      debugPrint('[VerifyController] Extraction error: $e\n$stackTrace');
      state = state.copyWith(
        isLoading: false,
        fields: const [],
        selectedImageBytes: document.bytes,
        selectedImagePath: document.path,
        selectedImageName: document.fileName,
        ocrImagePath: document.ocrImagePath,
        selectionId: document.id,
        stagingDirectory: document.stagingDirectory,
        extractionOrigin: ExtractionOrigin.failed,
        statusMessage: 'Report extraction failed: $e',
      );
    }
  }

  Future<void> loadSampleReport() async {
    state = state.copyWith(
      isLoading: false,
      fields: MockExtractionService.defaultFields,
      clearImage: true,
      extractionOrigin: ExtractionOrigin.sample,
      statusMessage: 'Sample values are for preview only and cannot be saved.',
    );
  }

  void clearAfterSave() {
    state = const VerifyState(
      statusMessage: 'Report saved. Select another document to continue.',
    );
  }
}

final verifyControllerProvider =
    NotifierProvider<VerifyController, VerifyState>(VerifyController.new);

final verifyProvider = verifyControllerProvider;
