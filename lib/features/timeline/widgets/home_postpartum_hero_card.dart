import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../onboarding/entry_state.dart';
import '../../postpartum/postpartum_provider.dart';

/// Prominent Postpartum Hero Card for Her (editable) and Him (read-only synced).
///
/// Shows weeks/days since delivery, an editable delivery date, and a Baby
/// Profile summary that stays blank until filled in (no pre-filled baby name
/// or birth weight). Uses only colors from `Theme.of(context).colorScheme`.
class HomePostpartumHeroCard extends ConsumerWidget {
  const HomePostpartumHeroCard({super.key, required this.isReadOnly});

  final bool isReadOnly;

  Future<void> _pickDeliveryDate(
    BuildContext context,
    WidgetRef ref,
    DateTime? currentDate,
  ) async {
    if (isReadOnly) return;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: currentDate ?? now,
      firstDate: now.subtract(const Duration(days: 365 * 2)),
      lastDate: now,
      helpText: 'Select Delivery Date',
      confirmText: 'Save',
    );
    if (picked != null) {
      ref.read(postpartumProvider.notifier).updateDeliveryDate(picked);
      ref.read(entryProvider.notifier).syncCurrentMotherSnapshot();
    }
  }

  Future<void> _openEditBabyProfileSheet(
    BuildContext context,
    WidgetRef ref,
    PostpartumState state,
  ) async {
    if (isReadOnly) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _EditBabyProfileSheet(
        initialName: state.babyName,
        initialBirthWeight: state.birthWeight,
        onSave: (name, weight) {
          ref
              .read(postpartumProvider.notifier)
              .updateBabyProfile(babyName: name, birthWeight: weight);
          ref.read(entryProvider.notifier).syncCurrentMotherSnapshot();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final lang = ref.watch(languageProvider);
    final state = ref.watch(postpartumProvider);
    final localizations = MaterialLocalizations.of(context);

    final hasDeliveryDate = state.deliveryDate != null;
    final days = state.babyAgeInDays;
    final weeks = days ~/ 7;
    final remainderDays = days % 7;
    final hasBabyName = state.babyName.trim().isNotEmpty;
    final hasBirthWeight = state.birthWeight.trim().isNotEmpty;
    final hasBabyProfile = hasBabyName || hasBirthWeight;

    final elapsedHeadline = hasDeliveryDate
        ? '$weeks ${weeks == 1 ? 'week' : 'weeks'}, $remainderDays ${remainderDays == 1 ? 'day' : 'days'}'
        : 'Delivery date not set';

    return Column(
      key: const ValueKey('postpartum-hero-card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Centered hero sitting directly on the soft mint gradient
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
                      ? '${hasDeliveryDate ? 'Week ${state.postpartumWeek}' : 'Postpartum'} • Synced from Her profile'
                      : hasDeliveryDate
                      ? '${AppStrings.t('Postpartum Journey', lang)} • Week ${state.postpartumWeek}'
                      : AppStrings.t('Postpartum Journey', lang),
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.successGreen,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                elapsedHeadline,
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
                hasDeliveryDate
                    ? 'Since delivery • Fourth-trimester recovery & newborn care'
                    : 'Add the delivery date to track weeks and days since birth.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.event_rounded,
                          size: 14,
                          color: AppTheme.successGreen,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          hasDeliveryDate
                              ? 'Delivered: ${localizations.formatMediumDate(state.deliveryDate!)}'
                              : 'Delivery date: Not set',
                          style: textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isReadOnly)
                    TextButton.icon(
                      key: const ValueKey(
                        'postpartum-edit-delivery-date-button',
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        foregroundColor: AppTheme.successGreen,
                      ),
                      onPressed: () =>
                          _pickDeliveryDate(context, ref, state.deliveryDate),
                      icon: const Icon(Icons.edit_calendar_rounded, size: 15),
                      label: Text(
                        hasDeliveryDate ? 'Edit Date' : 'Set Delivery Date',
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Baby Profile summary (borderless white card, blank until filled in)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.cardBg,
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            boxShadow: AppTheme.softShadow,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppTheme.tintMint,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.child_care_rounded,
                  color: AppTheme.successGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Baby Profile',
                            style: textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppTheme.successGreen,
                            ),
                          ),
                        ),
                        if (!isReadOnly)
                          TextButton.icon(
                            key: const ValueKey(
                              'postpartum-edit-baby-profile-button',
                            ),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              foregroundColor: AppTheme.successGreen,
                            ),
                            onPressed: () => _openEditBabyProfileSheet(
                              context,
                              ref,
                              state,
                            ),
                            icon: const Icon(Icons.edit_rounded, size: 14),
                            label: Text(hasBabyProfile ? 'Edit' : 'Add'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    if (!hasBabyProfile)
                      Text(
                        'No baby details added yet — tap Add to record baby name and birth weight.',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppTheme.textMuted,
                          height: 1.35,
                        ),
                      )
                    else ...[
                      Text(
                        hasBabyName ? state.babyName : 'Name not added',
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
                          if (hasBirthWeight)
                            _ProfileChip(
                              icon: Icons.scale_outlined,
                              label: 'Birth weight: ${state.birthWeight}',
                            ),
                          if (hasDeliveryDate)
                            _ProfileChip(
                              icon: Icons.cake_outlined,
                              label: '$days ${days == 1 ? 'day' : 'days'} old',
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileChip extends StatelessWidget {
  const _ProfileChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: colorScheme.onSecondaryContainer),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSecondaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EditBabyProfileSheet extends StatefulWidget {
  const _EditBabyProfileSheet({
    required this.initialName,
    required this.initialBirthWeight,
    required this.onSave,
  });

  final String initialName;
  final String initialBirthWeight;
  final void Function(String name, String weight) onSave;

  @override
  State<_EditBabyProfileSheet> createState() => _EditBabyProfileSheetState();
}

class _EditBabyProfileSheetState extends State<_EditBabyProfileSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _weightController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _weightController = TextEditingController(text: widget.initialBirthWeight);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Baby Profile',
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Leave any field blank if you prefer to fill it in later.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Baby name',
                hintText: 'Enter baby name',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _weightController,
              decoration: const InputDecoration(
                labelText: 'Birth weight',
                hintText: 'e.g., 3.1 kg',
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () {
                widget.onSave(
                  _nameController.text.trim(),
                  _weightController.text.trim(),
                );
                Navigator.of(context).pop();
              },
              child: const Text('Save Baby Profile'),
            ),
          ],
        ),
      ),
    );
  }
}
