import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../onboarding/entry_state.dart';
import '../../pregnancy/baby_growth_data.dart';
import '../../profile/profile_provider.dart';

/// Prominent Pregnancy Milestone Hero Card for both Mother and Father.
///
/// Shows exact gestational age (`Week X, Day Y`), trimester progress bar across
/// T1/T2/T3, editable Estimated Due Date / LMP (for Mother), and a friendly
/// week-by-week Baby Growth snapshot. Uses only `Theme.of(context).colorScheme`.
class HomePregnancyGrowthCard extends ConsumerWidget {
  const HomePregnancyGrowthCard({super.key, required this.isReadOnly});

  final bool isReadOnly;

  Future<void> _openEditDueDateSheet(
    BuildContext context,
    WidgetRef ref,
    PregnancyProgress current,
  ) async {
    if (isReadOnly) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => _EditDueDateSheet(
        currentDueDate: current.estimatedDueDate,
        onSelectedDueDate: (edd) {
          ref.read(coupleProvider.notifier).setKeyDate(edd);
          ref.read(entryProvider.notifier).syncCurrentMotherSnapshot();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final lang = ref.watch(languageProvider);
    final couple = ref.watch(coupleProvider);
    final localizations = MaterialLocalizations.of(context);

    final progress = computePregnancyProgress(dueDate: couple.keyDate);
    final growth = progress.babyGrowth;

    final t1Fill = (progress.weeks / 12).clamp(0.0, 1.0);
    final t2Fill = ((progress.weeks - 12) / 15).clamp(0.0, 1.0);
    final t3Fill = ((progress.weeks - 27) / 13).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Centered hero sitting directly on the soft peach gradient
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isReadOnly
                      ? '${progress.trimesterLabel} • Synced from Her profile'
                      : '${AppStrings.t('Pregnancy Journey', lang)} • ${progress.trimesterLabel}',
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.warmRose,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                progress.exactAgeLabel,
                textAlign: TextAlign.center,
                style: textTheme.headlineMedium?.copyWith(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textDark,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Due ${localizations.formatMediumDate(progress.estimatedDueDate)} • ${progress.daysToGo == 0 ? 'Due window here' : '${progress.daysToGo} days to go'}',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textMuted,
                ),
              ),
              if (!isReadOnly) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: AppTheme.warmRose,
                  ),
                  onPressed: () =>
                      _openEditDueDateSheet(context, ref, progress),
                  icon: const Icon(Icons.edit_rounded, size: 15),
                  label: Text(AppStrings.t('Edit Due Date', lang)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Segmented Trimester Progress Bar (T1, T2, T3)
        Row(
          children: [
            Expanded(
              flex: 12,
              child: _TrimesterBarSegment(
                label: 'T1 (1–12w)',
                fill: t1Fill,
                isActive: progress.trimester == 1,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 15,
              child: _TrimesterBarSegment(
                label: 'T2 (13–27w)',
                fill: t2Fill,
                isActive: progress.trimester == 2,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 13,
              child: _TrimesterBarSegment(
                label: 'T3 (28–40w)',
                fill: t3Fill,
                isActive: progress.trimester == 3,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Baby Growth Snapshot borderless white card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.cardBg,
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            boxShadow: AppTheme.softShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppTheme.tintPeach,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      growth.emoji,
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Baby Growth • Week ${growth.week}',
                          style: textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.warmRose,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          growth.sizeComparison,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            _GrowthMetricChip(
                              icon: Icons.straighten_rounded,
                              label: growth.lengthCm,
                            ),
                            _GrowthMetricChip(
                              icon: Icons.scale_rounded,
                              label: growth.weightGrams,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(color: AppTheme.borderLight, height: 1),
              const SizedBox(height: 10),
              Text(
                "This week's milestone",
                style: textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                growth.milestoneSummary,
                style: textTheme.bodySmall?.copyWith(
                  color: AppTheme.textMuted,
                  height: 1.38,
                ),
              ),
              if (isReadOnly) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.favorite_outline_rounded,
                      size: 16,
                      color: AppTheme.warmRose,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Partner tip: Ask how she feels today and help keep water & snacks handy.',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppTheme.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TrimesterBarSegment extends StatelessWidget {
  const _TrimesterBarSegment({
    required this.label,
    required this.fill,
    required this.isActive,
  });

  final String label;
  final double fill;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: fill,
            minHeight: 6,
            backgroundColor: AppTheme.cardBg.withValues(alpha: 0.7),
            valueColor: AlwaysStoppedAnimation<Color>(
              isActive
                  ? AppTheme.warmRose
                  : AppTheme.warmRose.withValues(alpha: 0.35),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
            color: isActive
                ? colorScheme.onSurface
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _GrowthMetricChip extends StatelessWidget {
  const _GrowthMetricChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: colorScheme.onPrimaryContainer),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _EditDueDateSheet extends StatelessWidget {
  const _EditDueDateSheet({
    required this.currentDueDate,
    required this.onSelectedDueDate,
  });

  final DateTime currentDueDate;
  final ValueChanged<DateTime> onSelectedDueDate;

  Future<void> _pickDueDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: currentDueDate,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 300)),
      helpText: 'Select Estimated Due Date',
    );
    if (picked == null || !context.mounted) return;
    onSelectedDueDate(picked);
    Navigator.of(context).pop();
  }

  Future<void> _pickLmpDate(BuildContext context) async {
    final now = DateTime.now();
    final estimatedLmp = currentDueDate.subtract(const Duration(days: 280));
    final initial = estimatedLmp.isAfter(now) ? now : estimatedLmp;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now.subtract(const Duration(days: 310)),
      lastDate: now,
      helpText: 'Select Last Menstrual Period (LMP)',
    );
    if (picked == null || !context.mounted) return;
    onSelectedDueDate(picked.add(const Duration(days: 280)));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Update Pregnancy Timeline',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Choose either your Estimated Due Date or your Last Menstrual Period (LMP). Week, trimester, and baby growth update automatically and sync to Him.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _pickDueDate(context),
              icon: const Icon(Icons.event_rounded),
              label: const Text('Set Estimated Due Date (EDD)'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _pickLmpDate(context),
              icon: Icon(Icons.water_drop_outlined, color: colorScheme.primary),
              label: const Text('Calculate from Last Period (LMP)'),
            ),
          ],
        ),
      ),
    );
  }
}
