import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../sync/couple_sync_repository.dart';

/// Single-device session role: a device belongs to either the Mother (primary
/// owner of the active stage and pairing code) or the Father (secondary partner
/// synced read-only to the Mother via her 6-character pairing code).
enum UserRole {
  mother,
  father;

  String get label => this == UserRole.mother ? 'Mother' : 'Father';
  String get shortLabel => this == UserRole.mother ? 'Her' : 'Him';
  String get defaultPartnerId =>
      this == UserRole.mother ? 'primary_user' : 'secondary_user';

  bool get isMother => this == UserRole.mother;
  bool get isFather => this == UserRole.father;
}

@immutable
class PartnerProfile {
  final String id;
  final String name;
  final String role; // 'Her' (Mother) or 'Him' (Father)
  final String initials;
  final String bloodGroup;
  final int age;

  const PartnerProfile({
    required this.id,
    required this.name,
    required this.role,
    required this.initials,
    this.bloodGroup = '',
    this.age = 0,
  });

  String displayName({String fallback = ''}) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (fallback.isNotEmpty) return fallback;
    return role.toLowerCase() == 'him' ? 'Father' : 'Mother';
  }

  PartnerProfile copyWith({
    String? id,
    String? name,
    String? role,
    String? initials,
    String? bloodGroup,
    int? age,
  }) {
    return PartnerProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      initials: initials ?? this.initials,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      age: age ?? this.age,
    );
  }
}

@immutable
class CoupleState {
  final String coupleId;
  final String coupleName;
  final String sharedGoal;
  final UserRole role;
  final PartnerProfile primaryPartner;
  final PartnerProfile secondaryPartner;
  final bool isOnboardingComplete;
  final bool isPaired;
  final bool hasLocalSyncMatch;
  final String? partnerInviteCode;
  final DateTime? keyDate;

  const CoupleState({
    this.coupleId = '',
    this.coupleName = '',
    this.sharedGoal = '',
    this.role = UserRole.mother,
    this.primaryPartner = const PartnerProfile(
      id: 'primary_user',
      name: '',
      role: 'Her',
      initials: 'M',
    ),
    this.secondaryPartner = const PartnerProfile(
      id: 'secondary_user',
      name: '',
      role: 'Him',
      initials: 'F',
    ),
    this.isOnboardingComplete = false,
    this.isPaired = false,
    this.hasLocalSyncMatch = false,
    this.partnerInviteCode,
    this.keyDate,
  });

  PartnerProfile get motherProfile => primaryPartner;
  PartnerProfile get fatherProfile => secondaryPartner;

  /// The single profile active on this device session, strictly determined by
  /// [role]. There is no in-app dual-profile switcher.
  PartnerProfile get activePartner =>
      role.isMother ? primaryPartner : secondaryPartner;

  /// The other partner in the care circle.
  PartnerProfile get otherPartner =>
      role.isMother ? secondaryPartner : primaryPartner;

  /// Derived read-only ID of the active session user.
  String get activePartnerId => activePartner.id;

  List<PartnerProfile> get partners => [primaryPartner, secondaryPartner];

  CoupleState copyWith({
    String? coupleId,
    String? coupleName,
    String? sharedGoal,
    UserRole? role,
    PartnerProfile? primaryPartner,
    PartnerProfile? secondaryPartner,
    bool? isOnboardingComplete,
    bool? isPaired,
    bool? hasLocalSyncMatch,
    String? partnerInviteCode,
    bool clearPartnerInviteCode = false,
    DateTime? keyDate,
    bool clearKeyDate = false,
  }) {
    return CoupleState(
      coupleId: coupleId ?? this.coupleId,
      coupleName: coupleName ?? this.coupleName,
      sharedGoal: sharedGoal ?? this.sharedGoal,
      role: role ?? this.role,
      primaryPartner: primaryPartner ?? this.primaryPartner,
      secondaryPartner: secondaryPartner ?? this.secondaryPartner,
      isOnboardingComplete: isOnboardingComplete ?? this.isOnboardingComplete,
      isPaired: isPaired ?? this.isPaired,
      hasLocalSyncMatch: hasLocalSyncMatch ?? this.hasLocalSyncMatch,
      partnerInviteCode: clearPartnerInviteCode
          ? null
          : (partnerInviteCode ?? this.partnerInviteCode),
      keyDate: clearKeyDate ? null : (keyDate ?? this.keyDate),
    );
  }
}

class CoupleNotifier extends Notifier<CoupleState> {
  @override
  CoupleState build() {
    return const CoupleState();
  }

  /// Completes onboarding for the Mother (primary owner of stage & invite code).
  void completeOnboardingForSelf({
    required String name,
    required String partnerCode,
    DateTime? keyDate,
  }) {
    final cleanName = name.trim();
    final displayName = cleanName.isEmpty ? 'Mother' : cleanName;
    final initials = computeInitials(displayName, fallback: 'M');
    final cleanCode = partnerCode.trim().toUpperCase();

    state = state.copyWith(
      coupleId: 'couple_${cleanCode.toLowerCase()}',
      coupleName: displayName,
      sharedGoal: 'Healthy fertility & reproductive health journey',
      role: UserRole.mother,
      primaryPartner: PartnerProfile(
        id: 'primary_user',
        name: cleanName,
        role: 'Her',
        initials: initials,
      ),
      isOnboardingComplete: true,
      isPaired: false,
      hasLocalSyncMatch: false,
      partnerInviteCode: cleanCode,
      keyDate: keyDate,
      clearKeyDate: keyDate == null,
    );
  }

  /// Completes onboarding for the Father using Mother's 6-character code.
  /// If a local [syncedMotherSnapshot] matches the code, his session inherits
  /// her name, key date, and marks `isPaired = true`.
  void completeOnboardingWithPartnerCode({
    required String partnerName,
    required String partnerCode,
    MotherSyncSnapshot? syncedMotherSnapshot,
  }) {
    final cleanName = partnerName.trim();
    final cleanCode = partnerCode.trim().toUpperCase();
    final fatherDisplay = cleanName.isEmpty ? 'Father' : cleanName;
    final motherName = syncedMotherSnapshot?.motherName.trim() ?? '';
    final motherDisplay = motherName.isEmpty ? 'Mother' : motherName;
    final matched =
        syncedMotherSnapshot != null && syncedMotherSnapshot.inviteActive;

    state = state.copyWith(
      coupleId: 'couple_${cleanCode.toLowerCase()}',
      coupleName: matched ? '$motherDisplay & $fatherDisplay' : fatherDisplay,
      sharedGoal: 'Shared couple care & partner support',
      role: UserRole.father,
      primaryPartner: state.primaryPartner.copyWith(
        id: 'primary_user',
        name: motherName,
        role: 'Her',
        initials: computeInitials(motherName, fallback: 'M'),
      ),
      secondaryPartner: PartnerProfile(
        id: 'secondary_user',
        name: cleanName,
        role: 'Him',
        initials: computeInitials(cleanName, fallback: 'F'),
      ),
      isOnboardingComplete: true,
      isPaired: matched,
      hasLocalSyncMatch: matched,
      partnerInviteCode: cleanCode,
      keyDate: syncedMotherSnapshot?.keyDate,
      clearKeyDate: syncedMotherSnapshot?.keyDate == null,
    );
  }

  /// Marks this session as unpaired (e.g., when Mother revokes her pairing code).
  void markUnpaired() {
    state = state.copyWith(
      isPaired: false,
      hasLocalSyncMatch: false,
      clearPartnerInviteCode: true,
    );
  }

  void setPartnerInviteCode(String code) {
    state = state.copyWith(partnerInviteCode: code.trim().toUpperCase());
  }

  void clearPartnerInviteCode() {
    state = state.copyWith(clearPartnerInviteCode: true);
  }

  static String computeInitials(String name, {String fallback = 'U'}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return fallback;
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts.isNotEmpty && parts[0].isNotEmpty
        ? parts[0][0].toUpperCase()
        : fallback;
  }

  static String generate6CharPartnerCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random();
    return List.generate(
      6,
      (index) => chars[random.nextInt(chars.length)],
    ).join();
  }
}

final coupleProvider = NotifierProvider<CoupleNotifier, CoupleState>(() {
  return CoupleNotifier();
});

/// Convenience read-only provider for the current device's single role.
final sessionRoleProvider = Provider<UserRole>((ref) {
  return ref.watch(coupleProvider.select((state) => state.role));
});
