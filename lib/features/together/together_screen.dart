import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../couple/couple_hints_provider.dart';
import '../couple/couple_quizzes_card.dart';
import '../insights/mood_state_insight_card.dart';
import '../profile/profile_provider.dart';
import '../security/privacy_sync_provider.dart';
import '../stage/stage_provider.dart';

class TogetherScreen extends ConsumerWidget {
  const TogetherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    final couple = ref.watch(coupleProvider);
    final stage = ref.watch(stageProvider);
    final lock = ref.watch(privacySyncProvider);
    final hints = ref.watch(coupleHintsProvider);

    final partner = couple.activePartner;
    final other = couple.otherPartner;
    final otherName = other.name.trim().isEmpty ? 'Partner' : other.name.trim();

    final activeHint =
        (lock.shareQuizPartnerHints ||
            hints.activeSmartHint?.fromPartnerId == partner.id)
        ? hints.activeSmartHint
        : null;

    final pendingCheckups = hints.checkupReminders
        .where(
          (checkup) =>
              !checkup.isCompleted &&
              (checkup.stage == null || checkup.stage == stage),
        )
        .length;

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              16,
              16,
              16,
              kBottomNavigationBarHeight + 56,
            ),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.t('Together', language),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppTheme.textDark,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Stay connected with partner check-ins, quiz prompts, and gentle care hints.',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 16),
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: AppTheme.borderLight),
                ),
                child: ListTile(
                  leading: const Icon(
                    Icons.people_alt_outlined,
                    color: AppTheme.primaryTeal,
                  ),
                  title: const Text(
                    'Partner Period Lab View',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text(
                    'Grant or view explicit partner access for period lab summaries and tasks.',
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () => context.push('/partner-view'),
                ),
              ),
              const SizedBox(height: 12),
              CoupleQuizzesCard(
                language: language,
                partnerName: otherName,
                activePartnerId: partner.id,
                pendingCount: pendingCheckups,
                activeHint: activeHint,
              ),
              const SizedBox(height: 12),
              const PartnerSupportInsightCard(),
            ],
          ),
        ),
      ),
    );
  }
}
