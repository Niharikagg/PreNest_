import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';
import 'package:sqflite_sqlcipher/sqflite.dart' show DatabaseException;

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/models/extracted_field.dart';
import '../../core/models/medical_report.dart';
import '../../core/models/report_test_result.dart';
import '../../core/models/verified_result.dart';
import '../onboarding/mode_selection_state.dart';
import '../profile/profile_provider.dart';
import '../records/report_document_storage.dart';
import '../records/records_provider.dart';
import '../reports/extraction/normaliser.dart';
import '../stage/stage_provider.dart';
import 'verify_controller.dart';

class VerifyScreen extends ConsumerStatefulWidget {
  const VerifyScreen({super.key, this.initialDocument, this.onReportSaved});

  final SelectedReportDocument? initialDocument;
  final VoidCallback? onReportSaved;

  @override
  ConsumerState<VerifyScreen> createState() => _VerifyScreenState();
}

class _FieldEditModel {
  _FieldEditModel({required this.original})
    : nameController = TextEditingController(
        text: original.testNameStd ?? original.testNameRaw,
      ),
      valueController = TextEditingController(
        text: original.value?.toString() ?? '',
      ),
      unitController = TextEditingController(text: original.unit ?? '');

  final ExtractedField original;
  final TextEditingController nameController;
  final TextEditingController valueController;
  final TextEditingController unitController;

  void dispose() {
    nameController.dispose();
    valueController.dispose();
    unitController.dispose();
  }
}

class _VerifyScreenState extends ConsumerState<VerifyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reportDateController = TextEditingController();
  final _stageController = TextEditingController();
  final _trimesterController = TextEditingController();
  final _pregnancyWeekController = TextEditingController();
  final _contentScrollController = ScrollController();
  List<_FieldEditModel> _editModels = [];
  bool _previewExpanded = false;

  @override
  void initState() {
    super.initState();
    _updateEditModels(ref.read(verifyControllerProvider).fields);
    final document = widget.initialDocument;
    if (document != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(verifyControllerProvider.notifier).loadDocument(document);
        }
      });
    }
  }

  Future<void> _replaceDocument() async {
    final selected = await context.push<SelectedReportDocument>(
      '/scan',
      extra: true,
    );
    if (!mounted || selected == null) return;
    await ref.read(verifyControllerProvider.notifier).loadDocument(selected);
  }

  void _updateEditModels(List<ExtractedField> fields) {
    for (final model in _editModels) {
      model.dispose();
    }
    _editModels = fields
        .map((field) => _FieldEditModel(original: field))
        .toList();

    DateTime? extractedDate;
    String? extractedStage;
    int? extractedTrimester;
    int? extractedPregnancyWeek;
    for (final field in fields) {
      extractedDate ??= field.date;
      if (extractedStage == null && field.stage?.trim().isNotEmpty == true) {
        extractedStage = field.stage;
      }
      extractedTrimester ??= field.trimester;
      extractedPregnancyWeek ??= field.pregnancyWeek;
    }
    _reportDateController.text = _formatIsoDate(extractedDate);
    _stageController.text = _formatStage(extractedStage ?? '');
    _trimesterController.text = extractedTrimester?.toString() ?? '';
    _pregnancyWeekController.text = extractedPregnancyWeek?.toString() ?? '';
  }

  @override
  void dispose() {
    for (final model in _editModels) {
      model.dispose();
    }
    _reportDateController.dispose();
    _stageController.dispose();
    _trimesterController.dispose();
    _pregnancyWeekController.dispose();
    _contentScrollController.dispose();
    super.dispose();
  }

  Future<void> _retryExtraction() async {
    final state = ref.read(verifyControllerProvider);
    if (state.ocrImagePath == null || state.selectedImageBytes == null) {
      _showMessage('Choose the report document again before retrying.');
      return;
    }
    await ref.read(verifyControllerProvider.notifier).retryExtraction();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _onConfirm() async {
    final verifyState = ref.read(verifyControllerProvider);
    if (!verifyState.canSave ||
        verifyState.selectedImageBytes == null ||
        _editModels.isEmpty) {
      _showMessage('Select a report and extract results before saving.');
      return;
    }
    if (!_formKey.currentState!.validate()) {
      _showMessage(
        'Review the highlighted required information before saving.',
      );
      return;
    }

    final reportDate = _parseIsoDate(_reportDateController.text.trim());
    if (reportDate == null) return;

    final activePartner = ref.read(coupleProvider).activePartner;
    final reportId = 'report_${DateTime.now().microsecondsSinceEpoch}';
    final reportStage = _stageValueForStorage(_stageController.text);
    final trimester = int.tryParse(_trimesterController.text.trim());
    final pregnancyWeek = int.tryParse(_pregnancyWeekController.text.trim());

    final activeMode = ref
        .read(modeSelectionProvider)
        .activeMode(ref.read(stageProvider));
    final isPeriodMode = activeMode == PreNestMode.periodTracker;

    final results = <ReportTestResult>[];
    for (final model in _editModels) {
      final parsedValue = double.tryParse(model.valueController.text.trim());
      if (parsedValue == null) {
        _showMessage('Enter a valid number for every extracted result.');
        return;
      }
      final testName = model.nameController.text.trim();
      if (isPeriodMode &&
          !LabDictionary.periodTrackerCanonicalNames.contains(testName)) {
        continue;
      }
      final isModified =
          parsedValue != model.original.value ||
          model.unitController.text.trim() != (model.original.unit ?? '') ||
          testName !=
              (model.original.testNameStd ?? model.original.testNameRaw) ||
          reportDate != model.original.date ||
          reportStage != (model.original.stage ?? '') ||
          trimester != model.original.trimester ||
          pregnancyWeek != model.original.pregnancyWeek;

      results.add(
        ReportTestResult(
          id: '${reportId}_${model.original.id}',
          testNameStd: testName,
          value: parsedValue,
          unit: model.unitController.text.trim(),
          status: isModified
              ? VerificationStatus.corrected
              : VerificationStatus.confirmed,
          provenance: RecordProvenance.userVerified,
        ),
      );
    }

    if (results.isEmpty) {
      _showMessage(
        isPeriodMode
            ? 'No period/PCOS lab parameters matched. Only tracked period-mode tests can be saved in this mode.'
            : 'No verified results to save.',
      );
      return;
    }

    final documentStorage = ref.read(reportDocumentStorageProvider);
    String? originalDocumentPath;
    try {
      originalDocumentPath = await documentStorage.save(
        reportId: reportId,
        fileName: verifyState.selectedImageName ?? 'report.jpg',
        bytes: verifyState.selectedImageBytes!,
      );
      final report = MedicalReport(
        id: reportId,
        personId: activePartner.id,
        reportDate: reportDate,
        stage: reportStage.isEmpty ? null : reportStage,
        trimester: trimester,
        pregnancyWeek: pregnancyWeek,
        sourceName: verifyState.selectedImageName,
        originalDocumentPath: originalDocumentPath,
        provenance: RecordProvenance.userVerified,
        results: results,
      );
      await ref.read(recordsProvider.notifier).saveReport(report);
    } on ReportDocumentStorageException catch (error) {
      if (!mounted) return;
      _showMessage('Could not retain the original report locally: $error');
      return;
    } on DatabaseException catch (error) {
      if (originalDocumentPath != null) {
        try {
          await documentStorage.delete(originalDocumentPath);
        } on ReportDocumentStorageException catch (cleanupError) {
          if (!mounted) return;
          _showMessage(
            'Could not save this report locally: $error. '
            'The unsaved document also could not be removed: $cleanupError',
          );
          return;
        }
      }
      if (!mounted) return;
      _showMessage('Could not save this report locally: $error');
      return;
    }

    if (!mounted) return;
    final personName = activePartner.name.trim().isEmpty
        ? activePartner.role
        : activePartner.name.trim();
    final stagingDirectory = verifyState.stagingDirectory;
    if (stagingDirectory != null) {
      unawaited(_removeStagingDirectory(stagingDirectory));
    }
    ref.read(verifyControllerProvider.notifier).clearAfterSave();
    _showMessage(
      'Report saved for $personName. ${results.length} verified '
      '${results.length == 1 ? 'result' : 'results'} added.',
    );
    final onReportSaved = widget.onReportSaved;
    if (onReportSaved != null) {
      onReportSaved();
    } else {
      context.go('/reports');
    }
  }

  Future<void> _removeStagingDirectory(String path) async {
    try {
      final directory = Directory(path);
      if (await directory.exists()) await directory.delete(recursive: true);
    } on FileSystemException catch (error) {
      debugPrint('[VerifyScreen] Could not remove staged scan: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final activePartner = ref.watch(coupleProvider).activePartner;
    final theme = Theme.of(context);
    final verifyState = ref.watch(verifyControllerProvider);

    ref.listen<VerifyState>(verifyControllerProvider, (previous, next) {
      if ((previous?.isLoading == true && !next.isLoading) ||
          previous?.fields != next.fields) {
        setState(() => _updateEditModels(next.fields));
      }
    });

    final hasReport =
        verifyState.selectedImagePath != null ||
        verifyState.selectedImageBytes != null;
    final canConfirm =
        verifyState.canSave && hasReport && _editModels.isNotEmpty;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            controller: _contentScrollController,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Review Your Report',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: AppTheme.textDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Check the extracted information before saving.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildProfileBadge(context, activePartner),
                      if (verifyState.extractionOrigin ==
                          ExtractionOrigin.sample) ...[
                        const SizedBox(height: 12),
                        _buildNotice(
                          context,
                          icon: Icons.science_outlined,
                          message: 'Sample data only. It cannot be saved as a scanned report.',
                        ),
                      ],
                      if (verifyState.extractionOrigin ==
                          ExtractionOrigin.failed) ...[
                        const SizedBox(height: 12),
                        _buildNotice(
                          context,
                          icon: Icons.error_outline,
                          message:
                              verifyState.statusMessage ??
                              'Extraction failed. No results were saved.',
                          isError: true,
                        ),
                      ],
                      const SizedBox(height: 22),
                      _buildSectionHeading(
                        context,
                        number: '1',
                        title: 'Uploaded report',
                        subtitle: hasReport
                            ? 'Confirm this is the report you want to review.'
                            : 'Select a report image to get started.',
                      ),
                      const SizedBox(height: 10),
                      _buildReportViewer(context, verifyState),
                      if (hasReport) ...[
                        const SizedBox(height: 22),
                        _buildSectionHeading(
                          context,
                          number: '2',
                          title: 'Report information',
                          subtitle: 'Check the printed date and available context. We never guess missing details.',
                        ),
                        const SizedBox(height: 10),
                        _buildReportMetadataFields(context, activePartner),
                        if (verifyState.isLoading) ...[
                          const SizedBox(height: 22),
                          _buildExtractionProgress(context, verifyState),
                        ] else ...[
                          const SizedBox(height: 22),
                          _buildSectionHeading(
                            context,
                            number: '3',
                            title: 'Extracted results',
                            subtitle: 'Review each value against the report. You can edit the extracted text.',
                          ),
                          const SizedBox(height: 10),
                          _buildExtractedResults(context, activePartner),
                        ],
                      ] else if (verifyState.fields.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        _buildSectionHeading(
                          context,
                          number: '3',
                          title: 'Sample results',
                          subtitle: 'Internal preview only; these values are not linked to an uploaded report.',
                        ),
                        const SizedBox(height: 10),
                        _buildExtractedResults(context, activePartner),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        _buildConfirmationBar(context, canConfirm),
      ],
    );
  }

  Widget _buildProfileBadge(BuildContext context, PartnerProfile partner) {
    final name = partner.name.trim();
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const ValueKey('verify-active-profile'),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              partner.role == 'Her' ? Icons.person_outline : Icons.person,
              size: 17,
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
            const SizedBox(width: 6),
            Text(
              name.isEmpty ? partner.role : '${partner.role} · $name',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeading(
    BuildContext context, {
    required String number,
    required String title,
    required String subtitle,
  }) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotice(
    BuildContext context, {
    required IconData icon,
    required String message,
    bool isError = false,
  }) {
    final color = isError
        ? Theme.of(context).colorScheme.error
        : const Color(0xFF8A6A32);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError
            ? Theme.of(context).colorScheme.errorContainer
            : const Color(0xFFF7F3E9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportViewer(BuildContext context, VerifyState verifyState) {
    final theme = Theme.of(context);
    final bytes = verifyState.selectedImageBytes;
    final path = verifyState.selectedImagePath;
    final hasReport = bytes != null || path != null;
    final fileName = verifyState.selectedImageName ?? 'Selected report image';
    final isPdf = fileName.toLowerCase().endsWith('.pdf');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasReport) ...[
            Row(
              children: [
                Icon(
                  isPdf
                      ? Icons.picture_as_pdf_outlined
                      : Icons.insert_drive_file_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    fileName,
                    key: const ValueKey('verify-report-filename'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  key: const ValueKey('replace-report-button'),
                  onPressed: _replaceDocument,
                  child: const Text('Replace Document'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (verifyState.isLoading) ...[
              _buildNotice(
                context,
                icon: Icons.hourglass_top_rounded,
                message:
                    verifyState.statusMessage ?? 'Reading the selected report…',
              ),
              const SizedBox(height: 10),
            ],
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: _previewExpanded ? 360 : 190,
                width: double.infinity,
                child: ColoredBox(
                  color: theme.colorScheme.surfaceContainerLow,
                  child: isPdf && bytes != null
                      ? PdfPreview(
                          key: const ValueKey('verify-report-preview'),
                          build: (_) async => bytes,
                          allowPrinting: false,
                          allowSharing: false,
                          canChangePageFormat: false,
                          canChangeOrientation: false,
                          canDebug: false,
                          useActions: false,
                          maxPageWidth: 360,
                          padding: EdgeInsets.zero,
                          loadingWidget: const Center(
                            child: CircularProgressIndicator(),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) => InteractiveViewer(
                            boundaryMargin: EdgeInsets.zero,
                            minScale: 1,
                            maxScale: 4,
                            child: SizedBox(
                              width: constraints.maxWidth,
                              height: constraints.maxHeight,
                              child: bytes != null
                                  ? Image.memory(
                                      key: const ValueKey(
                                        'verify-report-preview',
                                      ),
                                      bytes,
                                      fit: BoxFit.contain,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              _buildPreviewMessage(
                                                context,
                                                'The report image preview could not be displayed.',
                                                Icons.broken_image_outlined,
                                              ),
                                    )
                                  : path != null && File(path).existsSync()
                                  ? Image.file(
                                      File(path),
                                      fit: BoxFit.contain,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              _buildPreviewMessage(
                                                context,
                                                'The selected image is unavailable for preview. You can retry or choose another image.',
                                                Icons.broken_image_outlined,
                                              ),
                                    )
                                  : _buildPreviewMessage(
                                      context,
                                      'The selected image is unavailable for preview. You can retry or choose another image.',
                                      Icons.broken_image_outlined,
                                    ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () =>
                    setState(() => _previewExpanded = !_previewExpanded),
                icon: Icon(
                  _previewExpanded ? Icons.unfold_less : Icons.unfold_more,
                  size: 18,
                ),
                label: Text(_previewExpanded ? 'Show less' : 'Expand preview'),
              ),
            ),
            if (verifyState.extractionOrigin == ExtractionOrigin.failed &&
                bytes != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _retryExtraction,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Retry Extraction'),
                ),
              ),
          ] else ...[
            Text(
              'Choose a report to extract and review its printed results.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('open-scan-options'),
              onPressed: () => context.go('/scan'),
              icon: const Icon(Icons.document_scanner_outlined, size: 18),
              label: const Text('Open Scan Options'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExtractionProgress(
    BuildContext context,
    VerifyState verifyState,
  ) {
    return _SectionCard(
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              verifyState.statusMessage ??
                  'Extracting text from the selected report image…',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewMessage(
    BuildContext context,
    String message,
    IconData icon,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildReportMetadataFields(
    BuildContext context,
    PartnerProfile activePartner,
  ) {
    final theme = Theme.of(context);
    final category = _reportCategory(_editModels);
    final hasPregnancyContext =
        activePartner.role == 'Her' ||
        _stageController.text.isNotEmpty ||
        _trimesterController.text.isNotEmpty ||
        _pregnancyWeekController.text.isNotEmpty;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ReadOnlyInfoRow(
            label: 'Profile',
            value: activePartner.role,
            icon: Icons.person_outline,
          ),
          const SizedBox(height: 12),
          _ReadOnlyInfoRow(
            label: 'Report type',
            value: category ?? 'Not detected',
            icon: Icons.description_outlined,
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const ValueKey('verified-report-date'),
            controller: _reportDateController,
            keyboardType: TextInputType.datetime,
            decoration: const InputDecoration(
              labelText: 'Report date *',
              hintText: 'YYYY-MM-DD',
              prefixIcon: Icon(Icons.calendar_today_outlined),
            ),
            validator: (value) => _parseIsoDate(value?.trim() ?? '') == null
                ? 'Enter the date printed on the report (YYYY-MM-DD).'
                : null,
          ),
          const SizedBox(height: 6),
          Text(
            'Required · If no date was extracted, enter the date shown on the report. No date is guessed.',
            style: theme.textTheme.bodySmall,
          ),
          if (hasPregnancyContext) ...[
            const SizedBox(height: 16),
            Text(
              'Pregnancy context',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              key: const ValueKey('verified-report-stage'),
              controller: _stageController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Pregnancy stage (optional)',
                hintText: 'Only if shown on the report',
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 390;
                final trimester = TextFormField(
                  key: const ValueKey('verified-report-trimester'),
                  controller: _trimesterController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Trimester (optional)',
                    hintText: '1–3',
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return null;
                    final number = int.tryParse(text);
                    return number == null || number < 1 || number > 3
                        ? 'Enter 1, 2, or 3'
                        : null;
                  },
                );
                final week = TextFormField(
                  key: const ValueKey('verified-report-week'),
                  controller: _pregnancyWeekController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Gestational week (optional)',
                    hintText: '1–42',
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return null;
                    final number = int.tryParse(text);
                    return number == null || number < 1 || number > 42
                        ? 'Enter a week from 1 to 42'
                        : null;
                  },
                );
                if (compact) {
                  return Column(
                    children: [trimester, const SizedBox(height: 12), week],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: trimester),
                    const SizedBox(width: 12),
                    Expanded(child: week),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExtractedResults(
    BuildContext context,
    PartnerProfile activePartner,
  ) {
    if (_editModels.isEmpty) {
      return _SectionCard(
        child: _buildNotice(
          context,
          icon: Icons.info_outline,
          message: 'No test results were extracted. Replace the report or rescan it. No sample values have been added.',
          isError: true,
        ),
      );
    }

    final missing = _missingExpectedResults(activePartner, _editModels);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < _editModels.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildResultCard(context, _editModels[index], index),
          ),
        for (final name in missing)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MissingResultRow(name: name),
          ),
        if (missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'These items were not extracted and will not be saved. Check the report before making any correction.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  Widget _buildResultCard(
    BuildContext context,
    _FieldEditModel model,
    int index,
  ) {
    final theme = Theme.of(context);
    final activePartner = ref.read(coupleProvider).activePartner;
    final savedReports =
        ref.watch(reportsByPersonProvider(activePartner.id)).asData?.value ??
        const <MedicalReport>[];
    final currentTestName = model.nameController.text.trim();
    final currentUnit = model.unitController.text.trim();
    final currentValue = double.tryParse(model.valueController.text.trim());
    final previousReading = _latestPreviousReading(
      savedReports,
      testName: currentTestName,
      unit: currentUnit,
    );
    final missingInformation =
        currentTestName.isEmpty ||
        model.valueController.text.trim().isEmpty ||
        currentUnit.isEmpty;
    final needsReview =
        model.original.status == ExtractionStatus.needsReview ||
        model.original.confidence < 0.8;

    return _SectionCard(
      key: ValueKey('extracted-result-${model.original.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Result ${index + 1}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusBadge(
                label: missingInformation
                    ? 'Missing information'
                    : needsReview
                    ? 'Needs review'
                    : 'Extracted',
                isWarning: missingInformation || needsReview,
              ),
            ],
          ),
          if (previousReading != null) ...[
            const SizedBox(height: 6),
            _PreviousComparisonBanner(
              previousValue: previousReading.value,
              previousDate: previousReading.date,
              unit: currentUnit.isNotEmpty ? currentUnit : previousReading.unit,
              currentValue: currentValue,
              printedRange: model.original.printedRange,
            ),
          ] else if (model.original.printedRange != null &&
              model.original.printedRange!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Reference range: ${model.original.printedRange}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (needsReview && !missingInformation) ...[
            const SizedBox(height: 5),
            Text(
              'OCR confidence: ${(model.original.confidence * 100).round()}%. Check this value against the report.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (needsReview && missingInformation) ...[
            const SizedBox(height: 5),
            Text(
              'OCR confidence: ${(model.original.confidence * 100).round()}%. Check the report for the missing information.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          TextFormField(
            key: ValueKey('verified-test-name-${model.original.id}'),
            controller: model.nameController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Test name *',
              hintText: 'As printed on the report',
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter the test name from the report.'
                : null,
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 360;
              final value = TextFormField(
                key: ValueKey('verified-test-value-${model.original.id}'),
                controller: model.valueController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Value *',
                  hintText: 'Enter the printed value',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter a value from the report.';
                  }
                  return double.tryParse(value.trim()) == null
                      ? 'Enter a valid number.'
                      : null;
                },
              );
              final unit = TextFormField(
                key: ValueKey('verified-test-unit-${model.original.id}'),
                controller: model.unitController,
                decoration: const InputDecoration(
                  labelText: 'Unit *',
                  hintText: 'As printed',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter the unit from the report.'
                    : null,
              );
              if (compact) {
                return Column(
                  children: [value, const SizedBox(height: 12), unit],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: value),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: unit),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmationBar(BuildContext context, bool canConfirm) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Only reviewed, verified results will be saved to this profile.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  key: const ValueKey('confirm-save-report'),
                  onPressed: canConfirm ? _onConfirm : null,
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Confirm and Save Report'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static List<String> _missingExpectedResults(
    PartnerProfile partner,
    List<_FieldEditModel> models,
  ) {
    final names = models
        .expand(
          (model) => [
            model.original.testNameRaw,
            model.original.testNameStd ?? '',
            model.nameController.text,
          ],
        )
        .map(_canonicalTestName)
        .toSet();
    final hasCbc = names.any(
      const {'Hemoglobin', 'WBC Count', 'Platelet Count'}.contains,
    );
    final hasSemenAnalysis = names.any(
      const {
        'Semen Volume',
        'Sperm Concentration',
        'Progressive Motility',
        'Total Motility',
      }.contains,
    );
    final expected = hasCbc
        ? const ['Hemoglobin', 'WBC Count', 'Platelet Count']
        : hasSemenAnalysis
        ? const [
            'Semen Volume',
            'Sperm Concentration',
            'Progressive Motility',
            'Total Motility',
          ]
        : const <String>[];
    if (expected.isEmpty) return const [];

    final relevantProfile = hasCbc
        ? partner.role == 'Her'
        : partner.role == 'Him';
    if (!relevantProfile) return const [];
    return expected.where((name) => !names.contains(name)).toList();
  }

  static String? _reportCategory(List<_FieldEditModel> models) {
    final names = models
        .expand(
          (model) => [
            model.original.testNameRaw,
            model.original.testNameStd ?? '',
            model.nameController.text,
          ],
        )
        .map(_canonicalTestName)
        .toSet();
    if (names.any(
      const {'Hemoglobin', 'WBC Count', 'Platelet Count'}.contains,
    )) {
      return 'CBC';
    }
    if (names.any(
      const {
        'Semen Volume',
        'Sperm Concentration',
        'Progressive Motility',
        'Total Motility',
      }.contains,
    )) {
      return 'Semen analysis';
    }
    return null;
  }

  static String _canonicalTestName(String name) {
    final normalized = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
    return switch (normalized) {
      'hemoglobin' || 'haemoglobin' || 'hb' || 'hgb' => 'Hemoglobin',
      'wbc' ||
      'wbc count' ||
      'total wbc count' ||
      'white blood cell count' => 'WBC Count',
      'platelet' || 'platelets' || 'platelet count' => 'Platelet Count',
      'semen volume' => 'Semen Volume',
      'sperm concentration' => 'Sperm Concentration',
      'progressive motility' => 'Progressive Motility',
      'total motility' => 'Total Motility',
      _ => name.trim(),
    };
  }

  static String _formatStage(String value) {
    return value
        .split(RegExp(r'[_\s]+'))
        .where((part) => part.isNotEmpty)
        .map(
          (part) =>
              '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  static String _stageValueForStorage(String value) {
    final trimmed = value.trim();
    return switch (trimmed.toLowerCase()) {
      'pregnancy' => 'pregnancy',
      'planning' => 'planning',
      'postpartum' => 'postpartum',
      _ => trimmed,
    };
  }

  static DateTime? _parseIsoDate(String text) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  static String _formatIsoDate(DateTime? date) {
    if (date == null) return '';
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}

({double value, String unit, DateTime date})? _latestPreviousReading(
  List<MedicalReport> reports, {
  required String testName,
  required String unit,
}) {
  if (testName.isEmpty) return null;
  final sorted = List<MedicalReport>.of(reports)
    ..sort((a, b) => b.reportDate.compareTo(a.reportDate));
  for (final report in sorted) {
    for (final result in report.results) {
      if (result.testNameStd == testName &&
          (unit.isEmpty || result.unit == unit) &&
          result.value.isFinite) {
        return (
          value: result.value,
          unit: result.unit,
          date: report.reportDate,
        );
      }
    }
  }
  return null;
}

class _PreviousComparisonBanner extends StatelessWidget {
  const _PreviousComparisonBanner({
    required this.previousValue,
    required this.previousDate,
    required this.unit,
    required this.currentValue,
    this.printedRange,
  });

  final double previousValue;
  final DateTime previousDate;
  final String unit;
  final double? currentValue;
  final String? printedRange;

  @override
  Widget build(BuildContext context) {
    final day = previousDate.day.toString().padLeft(2, '0');
    final month = previousDate.month.toString().padLeft(2, '0');
    final dateText = '$day/$month/${previousDate.year}';
    final prevText = previousValue == previousValue.roundToDouble()
        ? previousValue.toStringAsFixed(0)
        : previousValue.toStringAsFixed(1);
    final diffText = currentValue == null
        ? null
        : () {
            final diff = currentValue! - previousValue;
            final sign = diff >= 0 ? '+' : '';
            final formatted = diff == diff.roundToDouble()
                ? diff.toStringAsFixed(0)
                : diff.toStringAsFixed(1);
            return '$sign$formatted $unit';
          }();

    final parts = <String>[
      'Previous: $prevText $unit ($dateText)',
      if (diffText != null) 'Change: $diffText',
      if (printedRange != null && printedRange!.trim().isNotEmpty)
        'Ref: $printedRange',
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        parts.join(' · '),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: const Color(0xFF374151),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: child,
    );
  }
}

class _ReadOnlyInfoRow extends StatelessWidget {
  const _ReadOnlyInfoRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 19, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Text(value, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, this.isWarning = false});

  final String label;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final color = isWarning
        ? const Color(0xFF886524)
        : Theme.of(context).colorScheme.primary;
    final background = isWarning
        ? const Color(0xFFF7F3E9)
        : Theme.of(context).colorScheme.primaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _MissingResultRow extends StatelessWidget {
  const _MissingResultRow({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      child: Row(
        children: [
          const Icon(Icons.remove_circle_outline, color: Color(0xFF8A6A32)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(name, style: Theme.of(context).textTheme.bodyMedium),
          ),
          const _StatusBadge(label: 'Not extracted', isWarning: true),
        ],
      ),
    );
  }
}
