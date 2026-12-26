import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../onboarding/mode_selection_state.dart';
import '../records/records_screen.dart';
import '../stage/stage_provider.dart';
import '../trends/trends_screen.dart';

enum _LabsTab { records, trends, panels, summary }

/// Consolidated **Labs** tab hub organizing report scanning, verified records,
/// safe trends, PCOS/preconception panels, and the one-page doctor summary PDF.
class LabsHubScreen extends ConsumerStatefulWidget {
  const LabsHubScreen({super.key});

  @override
  ConsumerState<LabsHubScreen> createState() => _LabsHubScreenState();
}

class _LabsHubScreenState extends ConsumerState<LabsHubScreen> {
  _LabsTab _activeTab = _LabsTab.records;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final language = ref.watch(languageProvider);
    final stage = ref.watch(stageProvider);
    final mode = ref.watch(modeSelectionProvider).activeMode(stage);

    return ColoredBox(
      color: AppTheme.scaffoldBg,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.spacePage,
                  AppTheme.spacePage,
                  AppTheme.spacePage,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.t('Labs', language),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Verified reports, safe trends & clinical panels',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const ValueKey('labs-scan-report-cta'),
                      onPressed: () => context.push('/scan'),
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: Text(AppStrings.t('Scan Lab Report', language)),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primaryTeal,
                        foregroundColor: AppTheme.cardBg,
                        minimumSize: const Size.fromHeight(52),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        shape: const StadiumBorder(),
                        elevation: 0,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const ShapeDecoration(
                        color: AppTheme.surfaceMuted,
                        shape: StadiumBorder(),
                      ),
                      child: SegmentedButton<_LabsTab>(
                        showSelectedIcon: false,
                        style: ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          ),
                          shape: const WidgetStatePropertyAll(StadiumBorder()),
                          side: const WidgetStatePropertyAll(BorderSide.none),
                          backgroundColor: WidgetStateProperty.resolveWith((
                            states,
                          ) {
                            if (states.contains(WidgetState.selected)) {
                              return AppTheme.cardBg;
                            }
                            return Colors.transparent;
                          }),
                          foregroundColor: WidgetStateProperty.resolveWith((
                            states,
                          ) {
                            if (states.contains(WidgetState.selected)) {
                              return AppTheme.primaryTealDark;
                            }
                            return AppTheme.textMuted;
                          }),
                          textStyle: const WidgetStatePropertyAll(
                            TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        segments: const [
                          ButtonSegment<_LabsTab>(
                            value: _LabsTab.records,
                            label: Text(
                              'Records',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<_LabsTab>(
                            value: _LabsTab.trends,
                            label: Text(
                              'Trends',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<_LabsTab>(
                            value: _LabsTab.panels,
                            label: Text(
                              'Panels',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<_LabsTab>(
                            value: _LabsTab.summary,
                            label: Text(
                              'PDF',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: {_activeTab},
                        onSelectionChanged: (selection) {
                          setState(() => _activeTab = selection.first);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: switch (_activeTab) {
                  _LabsTab.records => _buildRecordsSection(
                    context,
                    colorScheme,
                  ),
                  _LabsTab.trends => const TrendsScreen(),
                  _LabsTab.panels => _buildPanelsSection(
                    context,
                    theme,
                    colorScheme,
                    mode,
                  ),
                  _LabsTab.summary => _buildSummarySection(
                    context,
                    theme,
                    colorScheme,
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecordsSection(BuildContext context, ColorScheme colorScheme) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => context.push('/reports'),
              icon: Icon(
                Icons.folder_copy_outlined,
                size: 16,
                color: colorScheme.primary,
              ),
              label: Text(
                'All Saved Reports',
                style: TextStyle(color: colorScheme.primary),
              ),
            ),
          ),
        ),
        const Expanded(child: RecordsScreen()),
      ],
    );
  }

  Widget _buildPanelsSection(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
    PreNestMode mode,
  ) {
    if (mode == PreNestMode.postpartum) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _PostpartumRecoveryLabPanelCard(
            theme: theme,
            colorScheme: colorScheme,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceMuted,
              borderRadius: BorderRadius.circular(AppTheme.radiusTile),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Reference ranges vary by laboratory and postpartum stage. PreNest does not diagnose conditions — always review results with your doctor.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (mode == PreNestMode.planningPregnancy) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _PreconceptionLabPanelCard(theme: theme, colorScheme: colorScheme),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceMuted,
              borderRadius: BorderRadius.circular(AppTheme.radiusTile),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Reference ranges vary by laboratory. PreNest does not diagnose conditions — always review preconception results with your doctor.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (mode == PreNestMode.pregnant) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _PrenatalLabPanelCard(theme: theme, colorScheme: colorScheme),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceMuted,
              borderRadius: BorderRadius.circular(AppTheme.radiusTile),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Reference ranges vary by laboratory and trimester. PreNest does not diagnose conditions — always review results with your doctor.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        if (mode == PreNestMode.periodTracker) ...[
          _LabsActionCard(
            icon: Icons.biotech_outlined,
            title: 'PCOS Hormone & Metabolic Panel',
            subtitle:
                'Track 10 clinical markers with lab-printed reference ranges.',
            badgeText: 'Recommended',
            onTap: () => context.push('/pcos-lab-panel'),
          ),
          const SizedBox(height: 12),
          _LabsActionCard(
            icon: Icons.checklist_rtl_outlined,
            title: 'PCOS Self-Check',
            subtitle: 'Guided, non-diagnostic rule-based symptom screening.',
            onTap: () => context.push('/pcos-self-check'),
          ),
          const SizedBox(height: 12),
        ],
        _LabsActionCard(
          icon: Icons.monitor_heart_outlined,
          title: 'Vitals Log',
          subtitle: 'Log blood pressure, weight, temperature & cycle vitals.',
          onTap: () => context.push('/vitals'),
        ),
        const SizedBox(height: 12),
        _LabsActionCard(
          icon: Icons.description_outlined,
          title: 'Saved Lab Reports',
          subtitle:
              'Browse all verified PDF and scanned lab reports by profile.',
          onTap: () => context.push('/reports'),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceMuted,
            borderRadius: BorderRadius.circular(AppTheme.radiusTile),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Reference ranges vary by laboratory and cycle phase. PreNest does not diagnose conditions — always review results with your doctor.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummarySection(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Card(
          color: AppTheme.cardBg,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: AppTheme.tintLilac,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 26,
                    color: AppTheme.primaryTeal,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'One-Page Doctor Summary PDF',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppTheme.textDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Compile verified lab results, key trends, active reminders, and your custom questions into a clean one-page PDF ready to share or print at your next visit.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => context.push('/doctor-summary'),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Open Doctor Summary PDF'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primaryTeal,
                      foregroundColor: AppTheme.cardBg,
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PreconceptionLabPanelCard extends StatelessWidget {
  const _PreconceptionLabPanelCard({
    required this.theme,
    required this.colorScheme,
  });

  final ThemeData theme;
  final ColorScheme colorScheme;

  static const _markers = [
    (
      name: 'Semen Analysis',
      roleBadge: 'For Him',
      note: 'Volume, count, motility & morphology baseline',
      icon: Icons.biotech_outlined,
    ),
    (
      name: 'Blood Sugar (Fasting / HbA1c)',
      roleBadge: 'Both',
      note: 'Metabolic & glycemic readiness screening',
      icon: Icons.water_drop_outlined,
    ),
    (
      name: 'Blood Pressure',
      roleBadge: 'Both',
      note: 'Cardiovascular baseline ahead of conception',
      icon: Icons.monitor_heart_outlined,
    ),
    (
      name: 'Carrier & Infection Screening',
      roleBadge: 'Both',
      note: 'Doctor-advised genetic carrier & infectious panel',
      icon: Icons.verified_user_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('preconception-lab-panel-card'),
      color: AppTheme.cardBg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: AppTheme.tintLilac,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.biotech_outlined,
                    color: AppTheme.primaryTeal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Preconception Panel (For Him + Both)',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppTheme.textDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Baseline screening for Planning mode',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.warmRoseLight,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Planning',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppTheme.warmRoseDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < _markers.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: AppTheme.borderLight),
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4,
                ),
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppTheme.tintLilac,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _markers[i].icon,
                    size: 18,
                    color: AppTheme.primaryTeal,
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _markers[i].name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppTheme.textDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryTealLight,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _markers[i].roleBadge,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppTheme.primaryTealDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                subtitle: Text(
                  _markers[i].note,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.textMuted,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textMuted,
                  size: 20,
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => context.push('/scan'),
              icon: const Icon(Icons.document_scanner_outlined, size: 18),
              label: const Text('Scan Preconception Report'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryTealLight,
                foregroundColor: AppTheme.primaryTealDark,
                shape: const StadiumBorder(),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostpartumRecoveryLabPanelCard extends StatelessWidget {
  const _PostpartumRecoveryLabPanelCard({
    required this.theme,
    required this.colorScheme,
  });

  final ThemeData theme;
  final ColorScheme colorScheme;

  static const _markers = [
    (
      name: 'Haemoglobin / CBC',
      note: 'Postpartum anemia & recovery blood count check',
      icon: Icons.bloodtype_outlined,
    ),
    (
      name: 'TSH / Thyroid',
      note: 'Postnatal thyroid function screening',
      icon: Icons.monitor_heart_outlined,
    ),
    (
      name: 'Iron / Ferritin',
      note: 'Iron stores & fatigue recovery marker',
      icon: Icons.science_outlined,
    ),
    (
      name: 'Blood Sugar / Postnatal Glucose',
      note: 'Post-delivery glucose follow-up check',
      icon: Icons.water_drop_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('postpartum-recovery-lab-panel-card'),
      color: AppTheme.cardBg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: AppTheme.tintLilac,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.biotech_outlined,
                    color: AppTheme.primaryTeal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Postpartum Recovery Panel',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppTheme.textDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '4 core recovery markers for Postpartum mode',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.warmRoseLight,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Postpartum',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppTheme.warmRoseDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < _markers.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: AppTheme.borderLight),
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4,
                ),
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppTheme.tintLilac,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _markers[i].icon,
                    size: 18,
                    color: AppTheme.primaryTeal,
                  ),
                ),
                title: Text(
                  _markers[i].name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppTheme.textDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  _markers[i].note,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.textMuted,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textMuted,
                  size: 20,
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => context.push('/scan'),
              icon: const Icon(Icons.document_scanner_outlined, size: 18),
              label: const Text('Scan Postpartum Report'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryTealLight,
                foregroundColor: AppTheme.primaryTealDark,
                shape: const StadiumBorder(),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrenatalLabPanelCard extends StatelessWidget {
  const _PrenatalLabPanelCard({required this.theme, required this.colorScheme});

  final ThemeData theme;
  final ColorScheme colorScheme;

  static const _markers = [
    (
      name: 'Haemoglobin',
      note: 'Anemia screening across trimesters',
      icon: Icons.bloodtype_outlined,
    ),
    (
      name: 'Blood Group & Rh',
      note: 'Baseline blood typing & Rh factor (shared view)',
      icon: Icons.science_outlined,
    ),
    (
      name: 'Fasting Glucose / OGTT',
      note: 'Gestational diabetes screening',
      icon: Icons.water_drop_outlined,
    ),
    (
      name: 'TSH',
      note: 'Trimester-aware thyroid function check',
      icon: Icons.monitor_heart_outlined,
    ),
    (
      name: 'Urine Protein',
      note: 'Routine preeclampsia & kidney check',
      icon: Icons.fact_check_outlined,
    ),
    (
      name: 'Platelets',
      note: 'CBC platelet count for delivery readiness',
      icon: Icons.biotech_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('prenatal-lab-panel-card'),
      color: AppTheme.cardBg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: AppTheme.tintLilac,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.biotech_outlined,
                    color: AppTheme.primaryTeal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Prenatal Lab Panel',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppTheme.textDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '6 core antenatal markers for Pregnancy mode',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.warmRoseLight,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Pregnancy',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppTheme.warmRoseDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < _markers.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: AppTheme.borderLight),
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4,
                ),
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppTheme.tintLilac,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _markers[i].icon,
                    size: 18,
                    color: AppTheme.primaryTeal,
                  ),
                ),
                title: Text(
                  _markers[i].name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppTheme.textDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  _markers[i].note,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.textMuted,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textMuted,
                  size: 20,
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => context.push('/scan'),
              icon: const Icon(Icons.document_scanner_outlined, size: 18),
              label: const Text('Scan Prenatal Report'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryTealLight,
                foregroundColor: AppTheme.primaryTealDark,
                shape: const StadiumBorder(),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LabsActionCard extends StatelessWidget {
  const _LabsActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badgeText,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? badgeText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      color: AppTheme.cardBg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppTheme.tintLilac,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppTheme.primaryTeal, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: AppTheme.textDark,
                          ),
                        ),
                        if (badgeText != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.warmRoseLight,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badgeText!,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppTheme.warmRoseDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
