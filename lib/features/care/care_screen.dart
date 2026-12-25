import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../insights/mood_state_insight_card.dart';
import '../profile/profile_provider.dart';
import '../reminders/medicine_reminders_card.dart';
import '../reminders/medicine_reminders_provider.dart';
import '../security/vault_lock_provider.dart';
import '../stage/stage_provider.dart';

class CareScreen extends ConsumerWidget {
  const CareScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    final couple = ref.watch(coupleProvider);
    final stage = ref.watch(stageProvider);
    final lock = ref.watch(privacySyncProvider);
    final reminders = ref.watch(medicineRemindersProvider);

    final partner = couple.activePartner;
    final other = couple.otherPartner;
    final otherName = other.name.trim().isEmpty ? 'Partner' : other.name.trim();
    final activeName = partner.name.trim().isEmpty
        ? (partner.role.toLowerCase() == 'him' ? 'Partner' : 'You')
        : partner.name.trim();

    final visibleReminders = reminders.where((reminder) {
      if (!lock.shareMedicineReminders &&
          reminder.partnerOwnerId != partner.id &&
          reminder.partnerOwnerId != 'all') {
        return false;
      }
      return (reminder.isSharedWithPartner ||
              reminder.partnerOwnerId == 'all' ||
              reminder.partnerOwnerId == partner.id) &&
          (reminder.stageScope == null || reminder.stageScope == stage);
    }).toList();

    final takenCount = visibleReminders
        .where((reminder) => reminder.takenToday)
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
                      AppStrings.t('Care', language),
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
                'Track discomforts, schedule reminders, and prepare for doctor visits.',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 16),
              Card(
                elevation: 0,
                color: AppTheme.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: AppTheme.borderLight),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTealLight,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.health_and_safety_rounded,
                      color: AppTheme.primaryTeal,
                    ),
                  ),
                  title: Text(
                    AppStrings.t('Symptom Checker', language),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                      fontSize: 14.5,
                    ),
                  ),
                  subtitle: const Text(
                    'Discomforts vs red flags • Prompt clinical triage',
                    style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: AppTheme.primaryTeal,
                  ),
                  onTap: () => context.push('/symptom-checker'),
                ),
              ),
              const SizedBox(height: 12),
              MedicineRemindersCard(
                activeName: activeName,
                otherName: otherName,
                language: language,
                takenCount: takenCount,
                totalCount: visibleReminders.length,
              ),
              const SizedBox(height: 12),
              const DoctorVisitQuestionsCard(),
            ],
          ),
        ),
      ),
    );
  }
}
