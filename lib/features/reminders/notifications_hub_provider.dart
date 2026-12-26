import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../couple/couple_hints_provider.dart';
import '../postpartum/postpartum_provider.dart';
import '../pregnancy/anc_planner_provider.dart';
import '../profile/profile_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';
import 'medicine_reminders_provider.dart';
import 'reminder.dart';

/// Filter categories for the unified Reminders & Notifications Hub.
enum ReminderCategory {
  all('All'),
  medicines('Medicines'),
  checkups('Checkups'),
  vaccines('Vaccines'),
  hints('Hints'),
  other('Other');

  final String label;
  const ReminderCategory(this.label);
}

/// Manages general, cycle, checkup, vaccination, and lab follow-up reminders
/// backed by the existing [LocalReminderService].
class OtherRemindersNotifier extends AsyncNotifier<List<Reminder>> {
  @override
  Future<List<Reminder>> build() async {
    return ref.read(localReminderServiceProvider).list();
  }

  Future<void> addReminder({
    required String title,
    required DateTime scheduledAt,
    String? note,
  }) async {
    final service = ref.read(localReminderServiceProvider);
    final reminder = Reminder(
      id: 'rem_${DateTime.now().millisecondsSinceEpoch}',
      title: title.trim(),
      scheduledAt: scheduledAt,
      note: (note != null && note.trim().isNotEmpty) ? note.trim() : null,
    );
    await service.create(reminder);
    state = AsyncData(await service.list());
  }

  Future<void> snoozeReminder(String id, {int minutes = 15}) async {
    final service = ref.read(localReminderServiceProvider);
    final current = await service.list();
    Reminder? match;
    for (final item in current) {
      if (item.id == id) {
        match = item;
        break;
      }
    }
    if (match == null) return;
    final snoozed = Reminder(
      id: match.id,
      title: match.title,
      scheduledAt: DateTime.now().add(Duration(minutes: minutes)),
      note: match.note,
    );
    await service.update(snoozed);
    state = AsyncData(await service.list());
  }

  Future<void> markDone(String id) async {
    final service = ref.read(localReminderServiceProvider);
    await service.delete(id);
    state = AsyncData(await service.list());
  }

  Future<void> deleteReminder(String id) async {
    final service = ref.read(localReminderServiceProvider);
    await service.delete(id);
    state = AsyncData(await service.list());
  }
}

/// Provider for custom/other reminders backed by [LocalReminderService].
final otherRemindersProvider =
    AsyncNotifierProvider<OtherRemindersNotifier, List<Reminder>>(
      OtherRemindersNotifier.new,
    );

/// Live count of pending/upcoming reminders across medicines, checkups,
/// vaccines, and custom reminders for the AppShell notification badge.
final upcomingReminderBadgeCountProvider = Provider<int>((ref) {
  final couple = ref.watch(coupleProvider);
  final currentStage = ref.watch(stageProvider);
  final activePartnerId = couple.activePartner.id;

  // 1. Pending medicines visible to the active user in the current stage
  final medicines = ref.watch(medicineRemindersProvider);
  final pendingMedicines = medicines.where((r) {
    final visible =
        r.isSharedWithPartner ||
        r.partnerOwnerId == 'all' ||
        r.partnerOwnerId == activePartnerId;
    final matchesStage = r.stageScope == null || r.stageScope == currentStage;
    return visible && matchesStage && !r.takenToday;
  }).length;

  // 2. Pending ANC checkups (in Pregnancy mode)
  final ancState = ref.watch(ancPlannerProvider);
  final pendingCheckups = currentStage == PregnancyStage.pregnancy
      ? ancState.visits.where((v) => !v.isCompleted).length
      : 0;

  // 3. Pending UIP newborn vaccines (in Postpartum mode)
  final postpartumState = ref.watch(postpartumProvider);
  int pendingVaccines = 0;
  if (currentStage == PregnancyStage.postpartum) {
    for (final group in kUipVaccineSchedule) {
      for (final vaccine in group.vaccines) {
        if (!postpartumState.vaccineRecords.containsKey(vaccine.id)) {
          pendingVaccines++;
        }
      }
    }
  }

  // 4. Unread opted-in partner hints sent by the other partner (ALL 4 modes)
  final hintsState = ref.watch(coupleHintsProvider);
  final unreadPartnerHints = hintsState
      .partnerVisibleHints(activePartnerId)
      .where((h) => !h.isAcknowledged)
      .length;

  // 5. Custom/other reminders
  final otherReminders = ref.watch(otherRemindersProvider).asData?.value ?? [];

  return pendingMedicines +
      pendingCheckups +
      pendingVaccines +
      unreadPartnerHints +
      otherReminders.length;
});
