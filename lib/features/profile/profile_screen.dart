import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../onboarding/entry_state.dart';
import '../onboarding/mode_selection_state.dart';
import '../onboarding/onboarding_mcq_models.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';
import 'profile_provider.dart';

/// Grouped **Profile** screen (pushed from the top-right AppBar icon) for
/// pairing code management, Mother-owned active mode switching (read-only
/// synced badge for Father), language selector, and App Lock & Privacy settings.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final couple = ref.watch(coupleProvider);
    final entry = ref.watch(entryProvider);
    final language = ref.watch(languageProvider);
    final stage = ref.watch(stageProvider);
    final modeState = ref.watch(modeSelectionProvider);
    final activeMode = modeState.activeMode(stage);
    final isFather = couple.role.isFather;
    final activeName = couple.activePartner.displayName(
      fallback: couple.role.label,
    );

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(title: Text(AppStrings.t('Profile', language))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              // Identity Header (no profile switcher)
              Card(
                elevation: 0,
                color: AppTheme.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard + 4),
                  side: const BorderSide(color: AppTheme.borderLight),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: AppTheme.tintLilac,
                        child: Text(
                          couple.activePartner.initials,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: AppTheme.primaryTealDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activeName,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: AppTheme.textDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.warmRoseLight,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${couple.role.label} • ${activeMode.badge}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppTheme.warmRoseDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // 1. Pairing Code
              _SectionLabel(
                isFather ? 'Paired Care Circle' : 'Partner Pairing Code',
              ),
              const SizedBox(height: 8),
              isFather
                  ? _FatherPairingCard(couple: couple, entry: entry)
                  : _MotherPairingCard(entry: entry),
              const SizedBox(height: 18),

              // 2. Active Mode
              const _SectionLabel('Active Mode'),
              const SizedBox(height: 8),
              _ActiveModeCard(
                activeMode: activeMode,
                isFather: isFather,
                language: language,
              ),
              const SizedBox(height: 18),

              // 3. Language selector
              _SectionLabel(AppStrings.t('Language', language)),
              const SizedBox(height: 8),
              Card(
                elevation: 0,
                color: AppTheme.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard + 2),
                  side: const BorderSide(color: AppTheme.borderLight),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              color: AppTheme.tintLilac,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.translate_rounded,
                              size: 18,
                              color: AppTheme.primaryTeal,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'App Language',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: AppTheme.textDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceMuted,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: SegmentedButton<AppLanguage>(
                          showSelectedIcon: false,
                          style: SegmentedButton.styleFrom(
                            shape: const StadiumBorder(),
                            side: BorderSide.none,
                            backgroundColor: Colors.transparent,
                            selectedBackgroundColor: AppTheme.primaryTeal,
                            selectedForegroundColor: AppTheme.cardBg,
                            foregroundColor: AppTheme.textMuted,
                            textStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          segments: AppLanguage.values
                              .map(
                                (lang) => ButtonSegment<AppLanguage>(
                                  value: lang,
                                  label: Text(
                                    lang.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          selected: {language},
                          onSelectionChanged: (selection) {
                            ref
                                .read(languageProvider.notifier)
                                .setLanguage(selection.first);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // 4. App Lock & Privacy
              const _SectionLabel('Security & Privacy'),
              const SizedBox(height: 8),
              Card(
                elevation: 0,
                color: AppTheme.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard + 2),
                  side: const BorderSide(color: AppTheme.borderLight),
                ),
                child: ListTile(
                  leading: _LeadingIconBox(
                    icon: Icons.lock_outline,
                    colorScheme: colorScheme,
                  ),
                  title: Text(
                    'App Lock & Privacy',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: AppTheme.textDark,
                    ),
                  ),
                  subtitle: Text(
                    'Biometric lock, offline storage & sharing defaults',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.textMuted,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textMuted,
                  ),
                  onTap: () => context.push('/privacy-sync'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: AppTheme.textMuted,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _LeadingIconBox extends StatelessWidget {
  const _LeadingIconBox({required this.icon, required this.colorScheme});

  final IconData icon;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: AppTheme.tintLilac,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 20, color: AppTheme.primaryTeal),
    );
  }
}

class _MotherPairingCard extends ConsumerWidget {
  const _MotherPairingCard({required this.entry});

  final EntryState entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasActiveCode =
        entry.inviteActive && entry.generatedInviteCode != null;

    return Card(
      elevation: 0,
      color: AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard + 2),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _LeadingIconBox(
                  icon: hasActiveCode
                      ? Icons.key_rounded
                      : Icons.key_off_rounded,
                  colorScheme: colorScheme,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasActiveCode
                            ? '6-Character Pairing Code'
                            : 'No Active Pairing Code',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasActiveCode
                            ? 'Share with your partner to sync stage & shared care.'
                            : 'Generate a code so your partner can connect.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (hasActiveCode) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.tintLilac,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderLight),
                ),
                child: Row(
                  children: [
                    const Spacer(),
                    Text(
                      entry.generatedInviteCode!,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 6,
                        color: AppTheme.primaryTealDark,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Share / Copy Code',
                      icon: const Icon(
                        Icons.copy_rounded,
                        color: AppTheme.primaryTealDark,
                      ),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: entry.generatedInviteCode!),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Pairing code ${entry.generatedInviteCode} copied to clipboard.',
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Regenerate'),
                      onPressed: () {
                        ref.read(entryProvider.notifier).generateInviteCode();
                        final code = ref
                            .read(entryProvider)
                            .generatedInviteCode;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('New pairing code generated: $code'),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.errorRed,
                        side: const BorderSide(color: AppTheme.errorRed),
                      ),
                      icon: const Icon(Icons.link_off_rounded, size: 16),
                      label: const Text('Revoke'),
                      onPressed: () => _confirmRevoke(context, ref),
                    ),
                  ),
                ],
              ),
            ] else ...[
              FilledButton.icon(
                icon: const Icon(Icons.add_link_rounded, size: 18),
                label: const Text('Generate Pairing Code'),
                onPressed: () {
                  ref.read(entryProvider.notifier).generateInviteCode();
                  final code = ref.read(entryProvider).generatedInviteCode;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Pairing code generated: $code')),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmRevoke(BuildContext context, WidgetRef ref) async {
    final colorScheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Revoke Pairing Code?'),
        content: const Text(
          'Your partner will not be able to connect with this code until you generate a new one.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(entryProvider.notifier).revokePairingCode();
    }
  }
}

class _FatherPairingCard extends ConsumerWidget {
  const _FatherPairingCard({required this.couple, required this.entry});

  final CoupleState couple;
  final EntryState entry;

  Future<void> _confirmUnpair(BuildContext context, WidgetRef ref) async {
    final colorScheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unpair from Her profile?'),
        content: const Text(
          'You will stop receiving synced updates from Her until you enter a pairing code again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Unpair'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(entryProvider.notifier).revokePairingCode();
      ref.read(coupleProvider.notifier).markUnpaired();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unpaired. You can re-pair with Her code anytime.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isPaired = couple.isPaired && entry.isPaired;
    final code = couple.partnerInviteCode ?? entry.partnerCode;

    return Card(
      elevation: 0,
      color: AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard + 2),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _LeadingIconBox(
                  icon: isPaired ? Icons.link_rounded : Icons.link_off_rounded,
                  colorScheme: colorScheme,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isPaired
                            ? 'Paired with ${couple.motherProfile.displayName()}'
                            : 'Not currently paired',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isPaired
                            ? 'Pairing code: ${code ?? '-'} • Synced read-only from Her'
                            : 'Enter Her 6-character code to sync Her active mode.',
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
            if (isPaired)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.errorRed,
                        side: const BorderSide(color: AppTheme.errorRed),
                      ),
                      icon: const Icon(Icons.link_off_rounded, size: 16),
                      label: const Text('Unpair'),
                      onPressed: () => _confirmUnpair(context, ref),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.sync_rounded, size: 16),
                      label: const Text('Re-pair'),
                      onPressed: () =>
                          context.push('/onboarding/partner-intake'),
                    ),
                  ),
                ],
              )
            else
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(
                  onPressed: () => context.push('/onboarding/partner-intake'),
                  child: const Text('Enter Pairing Code'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActiveModeCard extends ConsumerWidget {
  const _ActiveModeCard({
    required this.activeMode,
    required this.isFather,
    required this.language,
  });

  final PreNestMode activeMode;
  final bool isFather;
  final AppLanguage language;

  static const _modes = [
    (
      PreNestMode.periodTracker,
      PregnancyStage.trying,
      'Period Tracker',
      Icons.water_drop_outlined,
      AppTheme.tintBlush,
      AppTheme.floRed,
    ),
    (
      PreNestMode.planningPregnancy,
      PregnancyStage.plan,
      'Planning',
      Icons.spa_outlined,
      AppTheme.tintMint,
      AppTheme.successGreen,
    ),
    (
      PreNestMode.pregnant,
      PregnancyStage.pregnancy,
      'Pregnant',
      Icons.child_care_outlined,
      AppTheme.tintLilac,
      AppTheme.primaryTeal,
    ),
    (
      PreNestMode.postpartum,
      PregnancyStage.postpartum,
      'Postpartum',
      Icons.family_restroom_outlined,
      AppTheme.tintSky,
      AppTheme.primaryTealDark,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (isFather) {
      return Card(
        elevation: 0,
        color: AppTheme.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusCard + 2),
          side: const BorderSide(color: AppTheme.borderLight),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _LeadingIconBox(
                icon: Icons.sync_rounded,
                colorScheme: colorScheme,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeMode.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.warmRoseLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        "Synced from Her profile",
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppTheme.warmRoseDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.lock_outline,
                size: 18,
                color: AppTheme.textMuted,
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      elevation: 0,
      color: AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard + 2),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          for (var i = 0; i < _modes.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 68,
                endIndent: 16,
                color: AppTheme.borderLight,
              ),
            Builder(
              builder: (context) {
                final item = _modes[i];
                final isSelected = activeMode == item.$1;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: item.$5,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      item.$4,
                      size: 20,
                      color: item.$6,
                    ),
                  ),
                  title: Text(
                    AppStrings.t(item.$3, language),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: isSelected
                          ? AppTheme.primaryTealDark
                          : AppTheme.textDark,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                  trailing: isSelected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppTheme.primaryTeal,
                          size: 24,
                        )
                      : null,
                  onTap: () {
                    if (isSelected) return;
                    final couple = ref.read(coupleProvider);
                    ref.read(stageProvider.notifier).setStage(item.$2);
                    ref
                        .read(modeSelectionProvider.notifier)
                        .selectMode(item.$1);
                    ref
                        .read(entryProvider.notifier)
                        .syncCurrentMotherSnapshot();
                    context.push(
                      '/onboarding/questions?returnTo=/timeline',
                      extra: OnboardingMcqArgs(
                        role: UserRole.mother,
                        mode: item.$1,
                        displayName: couple.motherProfile.name.trim(),
                        fromProfileSwitch: true,
                        returnTo: '/timeline',
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
