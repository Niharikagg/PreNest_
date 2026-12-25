import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/medical_report.dart';
import '../onboarding/mode_selection_state.dart';
import '../profile/profile_provider.dart';
import '../records/records_provider.dart';
import '../stage/stage_provider.dart';
import 'trend_line_chart.dart';
import 'trend_models.dart';

class TrendsScreen extends ConsumerStatefulWidget {
  const TrendsScreen({super.key});

  @override
  ConsumerState<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends ConsumerState<TrendsScreen> {
  String? _activePersonId;
  String? _selectedTestName;

  @override
  Widget build(BuildContext context) {
    final couple = ref.watch(coupleProvider);
    final partner = couple.activePartner;
    if (_activePersonId != partner.id) {
      _activePersonId = partner.id;
      _selectedTestName = null;
    }

    final stage = ref.watch(stageProvider);
    final activeMode = ref.watch(modeSelectionProvider).activeMode(stage);
    final parameters = trendParametersFor(
      partner,
      periodMode: activeMode == PreNestMode.periodTracker,
    );
    final selectedParameter = parameters.firstWhere(
      (parameter) => parameter.testName == _selectedTestName,
      orElse: () => parameters.first,
    );
    final reports = ref.watch(reportsByPersonProvider(partner.id));
    final theme = Theme.of(context);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            children: [
              Text(
                'Trend Analysis',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF2E1F27),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Verified report readings for ${partner.name.trim().isEmpty ? partner.role : partner.name}',
                key: const ValueKey('trend-profile-context'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                key: const ValueKey('trend-profile-selector'),
                segments: [
                  ButtonSegment(
                    value: couple.primaryPartner.id,
                    icon: const Icon(Icons.female_rounded),
                    label: const Text('Her'),
                  ),
                  ButtonSegment(
                    value: couple.secondaryPartner.id,
                    icon: const Icon(Icons.male_rounded),
                    label: const Text('Him'),
                  ),
                ],
                selected: {partner.id},
                onSelectionChanged: (selection) {
                  if (selection.isNotEmpty) {
                    ref
                        .read(coupleProvider.notifier)
                        .switchPartner(selection.first);
                  }
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey('trend-parameter-${partner.id}'),
                initialValue: selectedParameter.testName,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Test parameter',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                items: [
                  for (final parameter in parameters)
                    DropdownMenuItem(
                      value: parameter.testName,
                      child: Text(
                        '${parameter.label} (${parameter.unit})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (testName) {
                  if (testName != null) {
                    setState(() => _selectedTestName = testName);
                  }
                },
              ),
              const SizedBox(height: 16),
              reports.when(
                loading: () => const _TrendLoadingState(),
                error: (error, stackTrace) => _TrendErrorState(
                  onRetry: () =>
                      ref.invalidate(reportsByPersonProvider(partner.id)),
                ),
                data: (savedReports) => _buildTrend(
                  context,
                  reports: savedReports,
                  personId: partner.id,
                  parameter: selectedParameter,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrend(
    BuildContext context, {
    required List<MedicalReport> reports,
    required String personId,
    required TrendParameter parameter,
  }) {
    final points = buildTrendPoints(
      reports: reports,
      personId: personId,
      parameter: parameter,
    );
    final summary = summarizeTrend(points);
    final theme = Theme.of(context);

    if (summary.count == 0) {
      return _TrendEmptyState(
        parameter: parameter,
        profileName: ref.read(coupleProvider).activePartner.name,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (summary.containsSynthetic) ...[
          const _SyntheticDataNotice(),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                parameter.label,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                parameter.referenceRange == null
                    ? 'Measured in ${parameter.unit}'
                    : 'Measured in ${parameter.unit} · Reference range: ${parameter.referenceRange}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              TrendLineChart(
                key: ValueKey('$personId:${parameter.testName}'),
                points: points,
                unit: parameter.unit,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'At a glance',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: itemWidth,
                  child: _SummaryTile(
                    label: 'Available readings',
                    value: '${summary.count}',
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _SummaryTile(
                    label: 'Earliest',
                    value:
                        '${_formatValue(summary.first!.value!)} ${parameter.unit}',
                    detail: _formatDate(summary.first!.date),
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _SummaryTile(
                    label: 'Latest',
                    value:
                        '${_formatValue(summary.latest!.value!)} ${parameter.unit}',
                    detail: _formatDate(summary.latest!.date),
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _SummaryTile(
                    label: 'Difference',
                    value: summary.difference == null
                        ? '—'
                        : '${summary.difference! >= 0 ? '+' : ''}${_formatValue(summary.difference!)} ${parameter.unit}',
                    detail: summary.difference == null
                        ? 'One reading only'
                        : 'Latest minus earliest',
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(
          'Descriptive readings only; this chart does not provide a medical interpretation.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _SyntheticDataNotice extends StatelessWidget {
  const _SyntheticDataNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('synthetic-trend-notice'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: const Row(
        children: [
          Icon(Icons.science_outlined, size: 18, color: Color(0xFF9A3412)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Includes synthetic demo readings; these are not genuine patient records.',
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

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({required this.label, required this.value, this.detail});

  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 82),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 2),
            Text(
              detail!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrendLoadingState extends StatelessWidget {
  const _TrendLoadingState();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(48),
    child: Center(
      child: Column(
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 12),
          Text('Loading verified report history…'),
        ],
      ),
    ),
  );
}

class _TrendEmptyState extends StatelessWidget {
  const _TrendEmptyState({required this.parameter, required this.profileName});

  final TrendParameter parameter;
  final String profileName;

  @override
  Widget build(BuildContext context) {
    final name = profileName.trim().isEmpty ? 'this profile' : profileName;
    return Container(
      key: const ValueKey('trend-empty-state'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.show_chart_rounded,
            size: 38,
            color: Color(0xFF8A5668),
          ),
          const SizedBox(height: 12),
          Text(
            'No verified ${parameter.label} readings for $name yet.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Save a verified report containing this parameter to add it to the chart.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => context.go('/verify'),
            icon: const Icon(Icons.document_scanner_outlined, size: 18),
            label: const Text('Scan and verify a report'),
          ),
        ],
      ),
    );
  }
}

class _TrendErrorState extends StatelessWidget {
  const _TrendErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('trend-error-state'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).colorScheme.error),
      ),
      child: Column(
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 36,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 10),
          const Text(
            'Saved report history could not be loaded.',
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
    );
  }
}

String _formatValue(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

String _formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}
