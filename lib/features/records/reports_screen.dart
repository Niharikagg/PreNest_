import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/medical_report.dart';
import '../../core/models/report_test_result.dart';
import '../../core/models/verified_result.dart';
import '../onboarding/mode_selection_state.dart';
import '../profile/profile_provider.dart';
import '../reports/extraction/normaliser.dart';
import '../stage/stage_provider.dart';
import 'report_document_screen.dart';
import 'records_provider.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final couple = ref.watch(coupleProvider);
    final stage = ref.watch(stageProvider);
    final activeMode = ref.watch(modeSelectionProvider).activeMode(stage);
    final allowedTests = activeMode == PreNestMode.periodTracker
        ? LabDictionary.periodTrackerCanonicalNames
        : null;
    final herHistory = ref.watch(
      reportsByPersonProvider(couple.primaryPartner.id),
    );
    final himHistory = ref.watch(
      reportsByPersonProvider(couple.secondaryPartner.id),
    );

    if (herHistory.hasError || himHistory.hasError) {
      return _ReportsError(
        onRetry: () {
          ref.invalidate(reportsByPersonProvider(couple.primaryPartner.id));
          ref.invalidate(reportsByPersonProvider(couple.secondaryPartner.id));
        },
      );
    }
    if (herHistory.isLoading || himHistory.isLoading) {
      return const _ReportsLoading();
    }

    final herReports = _verifiedReports(
      herHistory.requireValue,
      allowedTests: allowedTests,
    );
    final himReports = _verifiedReports(
      himHistory.requireValue,
      allowedTests: allowedTests,
    );
    final theme = Theme.of(context);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              Text(
                'Reports',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: const Color(0xFF2E1F27),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Persisted reports for both profiles',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              const _DemoReportsNotice(),
              const SizedBox(height: 22),
              _ReportSection(
                title: 'Her',
                profileName: couple.primaryPartner.name,
                reports: herReports,
                allowedTests: allowedTests,
              ),
              const SizedBox(height: 24),
              _ReportSection(
                title: 'Him',
                profileName: couple.secondaryPartner.name,
                reports: himReports,
                allowedTests: allowedTests,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

List<MedicalReport> _verifiedReports(
  List<MedicalReport> reports, {
  Set<String>? allowedTests,
}) {
  final eligible =
      reports
          .where(
            (report) =>
                _verifiedResults(report, allowedTests: allowedTests).isNotEmpty,
          )
          .toList()
        ..sort((a, b) => b.reportDate.compareTo(a.reportDate));
  return eligible;
}

List<ReportTestResult> _verifiedResults(
  MedicalReport report, {
  Set<String>? allowedTests,
}) {
  return report.results
      .where(
        (result) =>
            result.provenance == report.provenance &&
            (result.status == VerificationStatus.confirmed ||
                result.status == VerificationStatus.corrected) &&
            (allowedTests == null || allowedTests.contains(result.testNameStd)),
      )
      .toList(growable: false);
}

class _DemoReportsNotice extends StatelessWidget {
  const _DemoReportsNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('reports-provenance-notice'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        border: Border.all(color: const Color(0xFFFED7AA)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        children: [
          Icon(Icons.science_outlined, color: Color(0xFF9A3412), size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Synthetic demonstration reports are examples, not genuine patient records.',
              style: TextStyle(
                color: Color(0xFF7C2D12),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportSection extends StatelessWidget {
  const _ReportSection({
    required this.title,
    required this.profileName,
    required this.reports,
    this.allowedTests,
  });

  final String title;
  final String profileName;
  final List<MedicalReport> reports;
  final Set<String>? allowedTests;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayName = profileName.trim().isEmpty ? title : profileName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: title == 'Her'
                    ? AppTheme.tintBlush
                    : const Color(0xFFE7EFFF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                title == 'Her' ? Icons.female_rounded : Icons.male_rounded,
                color: title == 'Her'
                    ? const Color(0xFF80645D)
                    : const Color(0xFF355D9A),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    displayName,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${reports.length} ${reports.length == 1 ? 'report' : 'reports'}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (reports.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Text('No saved reports for $displayName yet.'),
          )
        else
          for (final report in reports)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ReportCard(report: report, allowedTests: allowedTests),
            ),
      ],
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, this.allowedTests});

  final MedicalReport report;
  final Set<String>? allowedTests;

  @override
  Widget build(BuildContext context) {
    final results = _verifiedResults(report, allowedTests: allowedTests);
    final metadata = _reportMetadata(report);
    final isSynthetic = report.provenance == RecordProvenance.syntheticDemo;
    final theme = Theme.of(context);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('report-card-${report.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () =>
            _showReportDetails(context, report, allowedTests: allowedTests),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.description_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.sourceName ?? 'Medical report',
                          key: ValueKey('report-name-${report.id}'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_formatDate(report.reportDate)} · ${results.length} verified ${results.length == 1 ? 'result' : 'results'}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              if (metadata.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final item in metadata)
                      _MetadataPill(
                        label: item,
                        color: const Color(0xFFF3F4F6),
                        foreground: const Color(0xFF4B5563),
                      ),
                  ],
                ),
              ],
              if (isSynthetic) ...[
                const SizedBox(height: 10),
                const _MetadataPill(
                  label: 'SYNTHETIC DEMO',
                  color: Color(0xFFFFF7ED),
                  foreground: Color(0xFF9A3412),
                  icon: Icons.science_outlined,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetadataPill extends StatelessWidget {
  const _MetadataPill({
    required this.label,
    required this.color,
    required this.foreground,
    this.icon,
  });

  final String label;
  final Color color;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

void _showReportDetails(
  BuildContext context,
  MedicalReport report, {
  Set<String>? allowedTests,
}) {
  final results = _verifiedResults(report, allowedTests: allowedTests);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => DraggableScrollableSheet(
      initialChildSize: 0.68,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) => Container(
        decoration: const BoxDecoration(
          color: AppTheme.scaffoldBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              report.sourceName ?? 'Medical report',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(_formatDate(report.reportDate)),
            const SizedBox(height: 12),
            if (report.provenance == RecordProvenance.syntheticDemo)
              const _DemoReportsNotice(),
            for (final metadata in _reportMetadata(report))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(metadata),
              ),
            const SizedBox(height: 20),
            if (report.originalDocumentPath != null ||
                (report.provenance == RecordProvenance.syntheticDemo &&
                    report.sourceName != null)) ...[
              OutlinedButton.icon(
                key: ValueKey('view-original-${report.id}'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReportDocumentScreen(report: report),
                    ),
                  );
                },
                icon: const Icon(Icons.open_in_new_outlined),
                label: const Text('View Original Report'),
              ),
              const SizedBox(height: 20),
            ],
            Text(
              'Verified test results',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final result in results) _ResultDetailRow(result: result),
          ],
        ),
      ),
    ),
  );
}

class _ResultDetailRow extends StatelessWidget {
  const _ResultDetailRow({required this.result});

  final ReportTestResult result;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              result.testNameStd,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            '${_formatValue(result.value)} ${result.unit}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

List<String> _reportMetadata(MedicalReport report) {
  final values = <String>[];
  if (report.stage != null && report.stage!.trim().isNotEmpty) {
    values.add(_titleCase(report.stage!));
  }
  if (report.trimester != null) {
    values.add(_trimesterLabel(report.trimester!));
  }
  if (report.pregnancyWeek != null) {
    values.add('Week ${report.pregnancyWeek}');
  }
  return values;
}

String _trimesterLabel(int trimester) {
  const ordinals = ['First', 'Second', 'Third'];
  return trimester >= 1 && trimester <= 3
      ? '${ordinals[trimester - 1]} trimester'
      : 'Trimester $trimester';
}

String _titleCase(String value) => value
    .split(RegExp(r'[_\s]+'))
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');

String _formatValue(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

class _ReportsLoading extends StatelessWidget {
  const _ReportsLoading();

  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 12),
        Text('Loading saved reports…'),
      ],
    ),
  );
}

class _ReportsError extends StatelessWidget {
  const _ReportsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 40),
          const SizedBox(height: 12),
          const Text(
            'Saved reports could not be loaded.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}
