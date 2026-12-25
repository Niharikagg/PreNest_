import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';

import '../../../app/providers.dart';
import '../../lock/auto_lock_controller.dart';
import '../../verify/verify_controller.dart';
import '../extraction/embedded_pdf_text_extractor.dart';
import 'capture_quality_check_service.dart';

typedef GalleryDocumentPicker = Future<List<PlatformFile>> Function();
typedef ScanSupportDirectoryProvider = Future<Directory> Function();
typedef ScanFileReader = Future<Uint8List> Function(File file);
typedef ScanFileWriter = Future<void> Function(File file, Uint8List bytes);
typedef ScanDirectoryCreator = Future<Directory> Function(Directory directory);
typedef PdfPageRasterizer = Future<Uint8List> Function(Uint8List pdfBytes);
typedef PdfEmbeddedTextReader = Future<String> Function(Uint8List pdfBytes);

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({
    super.key,
    this.returnSelectionToCaller = false,
    this.galleryPicker,
    this.supportDirectoryProvider,
    this.fileReader,
    this.fileWriter,
    this.directoryCreator,
    this.pdfPageRasterizer,
    this.pdfEmbeddedTextReader,
  });

  final bool returnSelectionToCaller;
  final GalleryDocumentPicker? galleryPicker;
  final ScanSupportDirectoryProvider? supportDirectoryProvider;
  final ScanFileReader? fileReader;
  final ScanFileWriter? fileWriter;
  final ScanDirectoryCreator? directoryCreator;
  final PdfPageRasterizer? pdfPageRasterizer;
  final PdfEmbeddedTextReader? pdfEmbeddedTextReader;

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  bool _isWorking = false;
  String? _errorMessage;
  bool _showFallbackActions = false;

  Future<void> _scanWithCamera() async {
    setState(() {
      _isWorking = true;
      _errorMessage = null;
      _showFallbackActions = false;
    });

    try {
      final result = await AutoLockController.runWithoutLock(
        () => ref.read(documentScannerServiceProvider).scanDocument(),
      );
      if (!mounted) return;
      if (result == null) {
        setState(() => _errorMessage = 'Scanning was cancelled.');
        return;
      }
      final image = result.images.firstOrNull;
      final pdf = result.pdfFile;
      if (image == null && pdf == null) {
        setState(() {
          _errorMessage = 'The scanner did not return a readable document. Please try again or pick a photo/PDF.';
          _showFallbackActions = true;
        });
        return;
      }

      final originalFile = pdf ?? image!;
      final bytes = await _readFile(originalFile);
      final ocrFile = image ?? await _preparePdfForOcr(pdf!, bytes);
      _openVerification(
        SelectedReportDocument(
          id: _newSelectionId(),
          path: originalFile.path,
          fileName: p.basename(originalFile.path),
          bytes: bytes,
          ocrImagePath: ocrFile.path,
          stagingDirectory: p.dirname(originalFile.path),
          captureQualityWarning: _qualityWarning(result.qualityResult),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('[ScanScreen] Document scanner failed: $error\n$stackTrace');
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not open scanner: $error';
          _showFallbackActions = true;
        });
      }
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _takePhotoFallback() async {
    setState(() {
      _isWorking = true;
      _errorMessage = null;
      _showFallbackActions = false;
    });

    try {
      final picked = await AutoLockController.runWithoutLock(
        () => ImagePicker().pickImage(
          source: ImageSource.camera,
          imageQuality: 95,
        ),
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        throw const FileSystemException('The captured photo is empty.');
      }

      final stagingDirectory = await _createStagingDirectory();
      final ext = p.extension(picked.name).isNotEmpty
          ? p.extension(picked.name).toLowerCase()
          : '.jpg';
      final originalFile = File(p.join(stagingDirectory.path, 'original$ext'));
      await _writeFile(originalFile, bytes);
      final qualityWarning = await _captureQualityWarning(originalFile);
      _openVerification(
        SelectedReportDocument(
          id: _newSelectionId(),
          path: originalFile.path,
          fileName: picked.name.isNotEmpty ? picked.name : 'report$ext',
          bytes: bytes,
          ocrImagePath: originalFile.path,
          stagingDirectory: stagingDirectory.path,
          captureQualityWarning: qualityWarning,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('[ScanScreen] Camera fallback failed: $error\n$stackTrace');
      if (mounted) {
        setState(() {
          _errorMessage =
              'Could not capture photo: $error. You can choose an image or PDF from the gallery instead.';
          _showFallbackActions = true;
        });
      }
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _chooseFromGallery() async {
    setState(() {
      _isWorking = true;
      _errorMessage = null;
    });

    try {
      final selectedFiles = await AutoLockController.runWithoutLock(
        () =>
            widget.galleryPicker?.call() ??
            FilePicker.pickFiles(
              type: FileType.custom,
              allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
            ),
      );
      if (selectedFiles.isEmpty) return;

      final selected = selectedFiles.first;
      final extension = p.extension(selected.name).toLowerCase();
      if (!const {
        '.jpg',
        '.jpeg',
        '.png',
        '.webp',
        '.pdf',
      }.contains(extension)) {
        throw const FormatException(
          'Choose a JPG, PNG, WebP image, or PDF report.',
        );
      }
      final bytes = await selected.readAsBytes();
      if (bytes.isEmpty) {
        throw const FileSystemException('The selected document is empty.');
      }

      final stagingDirectory = await _createStagingDirectory();
      final originalFile = File(
        p.join(stagingDirectory.path, 'original$extension'),
      );
      await _writeFile(originalFile, Uint8List.fromList(bytes));
      final isPdf = extension == '.pdf';
      final qualityWarning = isPdf
          ? null
          : await _captureQualityWarning(originalFile);
      final ocrFile = isPdf
          ? await _preparePdfForOcr(originalFile, bytes)
          : originalFile;
      _openVerification(
        SelectedReportDocument(
          id: _newSelectionId(),
          path: originalFile.path,
          fileName: selected.name,
          bytes: Uint8List.fromList(bytes),
          ocrImagePath: ocrFile.path,
          stagingDirectory: stagingDirectory.path,
          captureQualityWarning: qualityWarning,
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = 'Could not open that document: $error');
      }
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<File> _preparePdfForOcr(File pdfFile, Uint8List pdfBytes) async {
    String embeddedText;
    try {
      embeddedText =
          await (widget.pdfEmbeddedTextReader?.call(pdfBytes) ??
              const EmbeddedPdfTextExtractor().extract(pdfBytes));
    } on Exception catch (error, stackTrace) {
      debugPrint(
        '[ScanScreen] Embedded PDF text extraction failed; trying raster OCR: '
        '$error\n$stackTrace',
      );
      embeddedText = '';
    }
    if (embeddedText.trim().isNotEmpty &&
        ref
            .read(reportParserProvider)
            .parsePlainText(embeddedText, sourceConfidence: 0.95)
            .isNotEmpty) {
      final textFile = File(
        p.join(p.dirname(pdfFile.path), 'embedded-report-text.txt'),
      );
      await _writeFile(textFile, Uint8List.fromList(utf8.encode(embeddedText)));
      return textFile;
    }

    debugPrint(
      '[ScanScreen] No parseable embedded lab text found; rasterizing PDF page.',
    );
    return _rasterizePdf(pdfFile, pdfBytes);
  }

  Future<File> _rasterizePdf(File pdfFile, Uint8List pdfBytes) async {
    final pngBytes =
        await (widget.pdfPageRasterizer?.call(pdfBytes) ??
            _rasterizeFirstPdfPage(pdfBytes));
    final output = File(p.join(p.dirname(pdfFile.path), 'ocr-page-1.png'));
    await _writeFile(output, pngBytes);
    return output;
  }

  Future<Uint8List> _rasterizeFirstPdfPage(Uint8List pdfBytes) async {
    final firstPage = await Printing.raster(
      pdfBytes,
      pages: const [0],
      dpi: 300,
    ).first;
    final decoded = img.decodeImage(await firstPage.toPng());
    if (decoded == null) {
      throw const FormatException('The first PDF page could not be decoded.');
    }
    final enhanced = img.contrast(img.grayscale(decoded), contrast: 115);
    return Uint8List.fromList(img.encodePng(enhanced));
  }

  Future<Directory> _createStagingDirectory() async {
    final support =
        await (widget.supportDirectoryProvider ??
            getApplicationSupportDirectory)();
    final directory = Directory(
      p.join(support.path, 'pending_report_scans', _newSelectionId()),
    );
    return await (widget.directoryCreator?.call(directory) ??
        directory.create(recursive: true));
  }

  Future<Uint8List> _readFile(File file) =>
      widget.fileReader?.call(file) ?? file.readAsBytes();

  Future<void> _writeFile(File file, Uint8List bytes) =>
      widget.fileWriter?.call(file, bytes) ??
      file.writeAsBytes(bytes, flush: true);

  Future<String?> _captureQualityWarning(File imageFile) async {
    final quality = await CaptureQualityCheckService().check(imageFile);
    if (quality.isAcceptable) return null;
    final warning = _qualityWarning(quality);
    if (warning != null) {
      debugPrint('[ScanScreen] $warning');
    }
    return warning;
  }

  String? _qualityWarning(CaptureQualityResult? quality) {
    if (quality == null || quality.isAcceptable) return null;
    return 'Image quality may affect OCR: '
        '${quality.failureReasons.join(' ')} '
        'We will still try to extract the results; review them against the report.';
  }

  void _openVerification(SelectedReportDocument document) {
    if (widget.returnSelectionToCaller) {
      context.pop(document);
    } else {
      context.go('/verify', extra: document);
    }
  }

  String _newSelectionId() => 'scan_${DateTime.now().microsecondsSinceEpoch}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Scan a report',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: const Color(0xFF2E1F27),
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Capture a report or choose an existing image or PDF.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),
                _ScanOption(
                  key: const ValueKey('scan-camera-option'),
                  icon: Icons.document_scanner_outlined,
                  title: 'Scan with Camera',
                  subtitle: 'Capture and auto-crop a report',
                  filled: true,
                  isLoading: _isWorking,
                  onPressed: _isWorking ? null : _scanWithCamera,
                ),
                const SizedBox(height: 14),
                _ScanOption(
                  key: const ValueKey('scan-gallery-option'),
                  icon: Icons.photo_library_outlined,
                  title: 'Choose from Gallery',
                  subtitle: 'Select an image or PDF',
                  isLoading: _isWorking,
                  onPressed: _isWorking ? null : _chooseFromGallery,
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _errorMessage!,
                    key: const ValueKey('scan-error-message'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  if (_showFallbackActions) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          key: const ValueKey('scan-camera-fallback'),
                          onPressed: _isWorking ? null : _takePhotoFallback,
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Use Camera'),
                        ),
                        OutlinedButton.icon(
                          key: const ValueKey('scan-gallery-fallback'),
                          onPressed: _isWorking ? null : _chooseFromGallery,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Pick from Gallery'),
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScanOption extends StatelessWidget {
  const _ScanOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onPressed,
    this.filled = false,
    this.isLoading = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onPressed;
  final bool filled;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Material(
      color: filled ? color : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(minHeight: 88),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: filled
                  ? color
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            children: [
              if (isLoading)
                SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: filled ? Colors.white : color,
                  ),
                )
              else
                Icon(icon, size: 28, color: filled ? Colors.white : color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: filled ? Colors.white : const Color(0xFF2E1F27),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: filled
                            ? Colors.white.withValues(alpha: 0.88)
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_rounded,
                color: filled ? Colors.white : color,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
