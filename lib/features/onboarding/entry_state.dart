import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../couple/couple_hints_provider.dart';
import '../cycle/cycle_tracker_provider.dart';
import '../profile/profile_provider.dart';
import '../reminders/medicine_reminders_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';
import '../sync/couple_sync_repository.dart';
import 'mode_selection_state.dart';
import 'onboarding_persistence.dart';

/// Choice made by the user at the onboarding entry step.
enum SetupChoice { forMyself, fatherDirect, partnerCode }

/// Model capturing partner-specific private intake answers.
@immutable
class PartnerIntakeData {
  final bool ageConfirmed;
  final String? ageRange;
  final List<String> goals;
  final Map<String, bool> lifestyleHabits;
  final List<String> feelings;
  final DateTime? completedAt;

  const PartnerIntakeData({
    this.ageConfirmed = false,
    this.ageRange,
    this.goals = const [],
    this.lifestyleHabits = const {
      'regularSleep': true,
      'regularExercise': false,
      'moderateCaffeine': true,
      'substanceAvoidance': true,
    },
    this.feelings = const [],
    this.completedAt,
  });

  PartnerIntakeData copyWith({
    bool? ageConfirmed,
    String? ageRange,
    List<String>? goals,
    Map<String, bool>? lifestyleHabits,
    List<String>? feelings,
    DateTime? completedAt,
  }) {
    return PartnerIntakeData(
      ageConfirmed: ageConfirmed ?? this.ageConfirmed,
      ageRange: ageRange ?? this.ageRange,
      goals: goals ?? this.goals,
      lifestyleHabits: lifestyleHabits ?? this.lifestyleHabits,
      feelings: feelings ?? this.feelings,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PartnerIntakeData &&
          runtimeType == other.runtimeType &&
          ageConfirmed == other.ageConfirmed &&
          ageRange == other.ageRange &&
          listEquals(goals, other.goals) &&
          mapEquals(lifestyleHabits, other.lifestyleHabits) &&
          listEquals(feelings, other.feelings) &&
          completedAt == other.completedAt;

  @override
  int get hashCode =>
      ageConfirmed.hashCode ^
      ageRange.hashCode ^
      goals.hashCode ^
      lifestyleHabits.hashCode ^
      feelings.hashCode ^
      completedAt.hashCode;
}

/// State model representing the user's entry choice, pairing status,
/// active invite code, local sync match status, and private partner intake data.
@immutable
class EntryState {
  final SetupChoice? choice;
  final String? partnerCode;
  final bool isPaired;
  final bool hasMatchedMotherSnapshot;
  final String? syncedMotherName;
  final String? errorMessage;
  final String? generatedInviteCode;
  final bool inviteActive;
  final PartnerIntakeData? partnerIntake;

  const EntryState({
    this.choice,
    this.partnerCode,
    this.isPaired = false,
    this.hasMatchedMotherSnapshot = false,
    this.syncedMotherName,
    this.errorMessage,
    this.generatedInviteCode,
    this.inviteActive = true,
    this.partnerIntake,
  });

  UserRole get selectedRole =>
      (choice == SetupChoice.partnerCode || choice == SetupChoice.fatherDirect)
      ? UserRole.father
      : UserRole.mother;

  EntryState copyWith({
    SetupChoice? choice,
    String? partnerCode,
    bool? isPaired,
    bool? hasMatchedMotherSnapshot,
    String? syncedMotherName,
    bool clearSyncedMotherName = false,
    String? errorMessage,
    bool clearError = false,
    String? generatedInviteCode,
    bool? inviteActive,
    PartnerIntakeData? partnerIntake,
    bool clearGeneratedCode = false,
    bool clearPartnerCode = false,
    bool clearPartnerIntake = false,
  }) {
    return EntryState(
      choice: choice ?? this.choice,
      partnerCode: clearPartnerCode ? null : (partnerCode ?? this.partnerCode),
      isPaired: isPaired ?? this.isPaired,
      hasMatchedMotherSnapshot:
          hasMatchedMotherSnapshot ?? this.hasMatchedMotherSnapshot,
      syncedMotherName: clearSyncedMotherName
          ? null
          : (syncedMotherName ?? this.syncedMotherName),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      generatedInviteCode: clearGeneratedCode
          ? null
          : (generatedInviteCode ?? this.generatedInviteCode),
      inviteActive: inviteActive ?? this.inviteActive,
      partnerIntake: clearPartnerIntake
          ? null
          : (partnerIntake ?? this.partnerIntake),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EntryState &&
          runtimeType == other.runtimeType &&
          choice == other.choice &&
          partnerCode == other.partnerCode &&
          isPaired == other.isPaired &&
          hasMatchedMotherSnapshot == other.hasMatchedMotherSnapshot &&
          syncedMotherName == other.syncedMotherName &&
          errorMessage == other.errorMessage &&
          generatedInviteCode == other.generatedInviteCode &&
          inviteActive == other.inviteActive &&
          partnerIntake == other.partnerIntake;

  @override
  int get hashCode =>
      choice.hashCode ^
      partnerCode.hashCode ^
      isPaired.hashCode ^
      hasMatchedMotherSnapshot.hashCode ^
      syncedMotherName.hashCode ^
      errorMessage.hashCode ^
      generatedInviteCode.hashCode ^
      inviteActive.hashCode ^
      partnerIntake.hashCode;
}

/// Riverpod Notifier controlling the onboarding entry & pairing flow.
class EntryNotifier extends Notifier<EntryState> {
  @override
  EntryState build() {
    try {
      final role = ref
          .read(onboardingPersistenceProvider)
          .readSnapshot()
          .userRole;
      if (role == 'father') {
        return const EntryState(choice: SetupChoice.fatherDirect);
      }
      if (role == 'mother') {
        return const EntryState(choice: SetupChoice.forMyself);
      }
    } catch (_) {}
    return const EntryState();
  }

  /// Sets choice to Mother setup (`SetupChoice.forMyself`) and keeps invite active.
  void selectForMyself() {
    state = state.copyWith(
      choice: SetupChoice.forMyself,
      clearPartnerCode: true,
      isPaired: false,
      hasMatchedMotherSnapshot: false,
      clearSyncedMotherName: true,
      clearError: true,
    );
    try {
      unawaited(
        ref
            .read(onboardingPersistenceProvider)
            .setUserRole(UserRole.mother.name),
      );
      ref.read(coupleProvider.notifier).setRole(UserRole.mother);
    } catch (_) {}
  }

  /// Sets choice to direct Father onboarding (`SetupChoice.fatherDirect`)
  /// so he can pick a mode and answer his private 10-question set before pairing.
  void selectFatherDirect() {
    state = state.copyWith(
      choice: SetupChoice.fatherDirect,
      clearPartnerCode: true,
      isPaired: false,
      hasMatchedMotherSnapshot: false,
      clearSyncedMotherName: true,
      clearError: true,
    );
    try {
      unawaited(
        ref
            .read(onboardingPersistenceProvider)
            .setUserRole(UserRole.father.name),
      );
      ref.read(coupleProvider.notifier).setRole(UserRole.father);
    } catch (_) {}
  }

  /// Generates a fresh 6-character alphanumeric code, sets `inviteActive = true`,
  /// and saves Mother's current sync snapshot under that code.
  void generateInviteCode({String? explicitCode}) {
    final oldCode = state.generatedInviteCode;
    final newCode = (explicitCode != null && explicitCode.trim().length == 6)
        ? explicitCode.trim().toUpperCase()
        : CoupleNotifier.generate6CharPartnerCode();

    if (oldCode != null && oldCode != newCode) {
      try {
        ref.read(coupleSyncRepositoryProvider).revokeCodeSync(oldCode);
      } catch (_) {}
    }

    state = state.copyWith(
      generatedInviteCode: newCode,
      inviteActive: true,
      clearError: true,
    );

    try {
      ref.read(coupleProvider.notifier).setPartnerInviteCode(newCode);
    } catch (_) {}

    syncCurrentMotherSnapshot(overrideCode: newCode);
  }

  /// Saves Mother's latest stage, mode, reminders, and opted-in hint into the
  /// local sync repository under her active 6-character pairing code.
  void syncCurrentMotherSnapshot({String? overrideCode}) {
    final code = (overrideCode ?? state.generatedInviteCode ?? '')
        .trim()
        .toUpperCase();
    if (code.length != 6 || !state.inviteActive) return;

    try {
      final couple = ref.read(coupleProvider);
      if (couple.role.isFather) return;

      final stage = ref.read(stageProvider);
      final modeState = ref.read(modeSelectionProvider);
      final activeMode = modeState.activeMode(stage);
      final hintsState = ref.read(coupleHintsProvider);
      final reminders = ref.read(medicineRemindersProvider);
      final cycle = ref.read(cycleTrackerProvider);

      final hint = hintsState.activeSmartHint;
      final snapshot = MotherSyncSnapshot(
        pairingCode: code,
        inviteActive: true,
        motherName: couple.motherProfile.name.trim(),
        activeStageName: stage.name,
        activeModeName: activeMode.name,
        keyDateIso: couple.keyDate?.toIso8601String(),
        irregularCycleMode: modeState.irregularCycleMode,
        averageCycleLength: cycle.averageCycleLength,
        periodEntries: cycle.loggedPeriods
            .map((p) => p.toJson())
            .toList(growable: false),
        pregnancyDueDateIso: couple.keyDate?.toIso8601String(),
        milestoneNote: modeState.timelineOrMilestoneNote,
        sharedReminderIds: reminders
            .where((r) => r.isSharedWithPartner)
            .map((r) => r.id)
            .toList(growable: false),
        sharedReminders: reminders
            .where((r) => r.isSharedWithPartner)
            .map((r) => r.toJson())
            .toList(growable: false),
        sharedSmartHint: hint == null ? null : hint.toJson(),
        sharedHintsHistory: hintsState.allOptedInHints
            .map((h) => h.toJson())
            .toList(growable: false),
        updatedAtIso: DateTime.now().toIso8601String(),
      );

      ref.read(coupleSyncRepositoryProvider).saveSnapshotSync(snapshot);
    } catch (_) {
      // Allow standalone tests without all feature providers wired.
    }
  }

  /// Clears generatedInviteCode / partnerCode, invalidates the code in local
  /// sync storage, and sets `inviteActive = false`, `isPaired = false`.
  void revokePairingCode() {
    final codeToRevoke = state.generatedInviteCode ?? state.partnerCode;
    if (codeToRevoke != null && codeToRevoke.trim().isNotEmpty) {
      try {
        ref.read(coupleSyncRepositoryProvider).revokeCodeSync(codeToRevoke);
      } catch (_) {}
    }

    state = state.copyWith(
      clearGeneratedCode: true,
      clearPartnerCode: true,
      inviteActive: false,
      isPaired: false,
      hasMatchedMotherSnapshot: false,
      clearSyncedMotherName: true,
      clearError: true,
    );

    try {
      ref.read(coupleProvider.notifier).markUnpaired();
    } catch (_) {}
  }

  /// Validates a 6-character pairing code, trims & uppercases it, looks up the
  /// local Mother sync snapshot, and binds Father's stage to Mother's stage
  /// when matched. Returns `true` if the code format is valid.
  bool pairWithCode(String code) {
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.length != 6) {
      state = state.copyWith(
        errorMessage: 'Partner code must be exactly 6 characters.',
      );
      return false;
    }

    MotherSyncSnapshot? snapshot;
    try {
      snapshot = ref
          .read(coupleSyncRepositoryProvider)
          .loadSnapshotByCodeSync(cleanCode);
    } catch (_) {
      snapshot = null;
    }

    final matched = snapshot != null && snapshot.inviteActive;

    state = state.copyWith(
      choice: SetupChoice.partnerCode,
      partnerCode: cleanCode,
      isPaired: matched,
      hasMatchedMotherSnapshot: matched,
      syncedMotherName: matched ? snapshot.motherName : null,
      clearSyncedMotherName: !matched,
      errorMessage: matched
          ? null
          : 'No local Her profile matched $cleanCode yet. '
                'Running in temporary unpaired state until cloud sync is connected.',
      clearError: matched,
    );

    if (matched) {
      _applyMotherSnapshot(snapshot);
    }

    return true;
  }

  void _applyMotherSnapshot(MotherSyncSnapshot snapshot) {
    final matchedStage = PregnancyStage.values.firstWhere(
      (s) => s.name == snapshot.activeStageName,
      orElse: () => PregnancyStage.plan,
    );
    final matchedMode = PreNestMode.values.firstWhere(
      (m) => m.name == snapshot.activeModeName,
      orElse: () => PreNestMode.fromStage(matchedStage),
    );

    try {
      ref
          .read(modeSelectionProvider.notifier)
          .syncModeFromMother(
            matchedMode,
            irregularCycleMode: snapshot.irregularCycleMode,
            milestoneNote: snapshot.milestoneNote,
          );
    } catch (_) {}

    try {
      final syncedPeriods = snapshot.periodEntries
          .map(LoggedPeriod.fromJson)
          .toList(growable: false);
      if (syncedPeriods.isNotEmpty) {
        ref
            .read(cycleTrackerProvider.notifier)
            .syncFromMotherEntries(
              syncedPeriods,
              averageCycleLength: snapshot.averageCycleLength,
              irregularCycleMode: snapshot.irregularCycleMode,
            );
      }
    } catch (_) {}

    try {
      final dueOrKey = snapshot.pregnancyDueDate ?? snapshot.keyDate;
      if (dueOrKey != null) {
        ref.read(coupleProvider.notifier).setKeyDate(dueOrKey);
      }
    } catch (_) {}

    try {
      final syncedReminders = snapshot.sharedReminders
          .map(MedicineReminder.fromJson)
          .where((r) => r.name.isNotEmpty)
          .toList(growable: false);
      if (syncedReminders.isNotEmpty) {
        ref
            .read(medicineRemindersProvider.notifier)
            .mergeSyncedReminders(syncedReminders);
      }
    } catch (_) {}

    try {
      final syncedHints = <SmartPartnerHint>[
        ...snapshot.sharedHintsHistory.map(SmartPartnerHint.fromJson),
        if (snapshot.sharedSmartHint != null)
          SmartPartnerHint.fromJson(snapshot.sharedSmartHint!),
      ].where((h) => h.isOptedIn && h.hintText.trim().isNotEmpty).toList();
      if (syncedHints.isNotEmpty) {
        ref.read(coupleHintsProvider.notifier).mergeSyncedHints(syncedHints);
      }
    } catch (_) {}
  }

  /// Saves the partner's completed private intake data.
  void savePartnerIntake(PartnerIntakeData intake) {
    state = state.copyWith(
      partnerIntake: intake.copyWith(completedAt: DateTime.now()),
    );
  }

  /// Resets choice and pairing state back to defaults.
  void resetChoice() {
    state = const EntryState();
  }
}

/// Riverpod provider for onboarding entry state.
final entryProvider = NotifierProvider<EntryNotifier, EntryState>(() {
  return EntryNotifier();
});

/// Dedicated provider for partner intake data.
final partnerIntakeProvider = Provider<PartnerIntakeData?>((ref) {
  return ref.watch(entryProvider).partnerIntake;
});
