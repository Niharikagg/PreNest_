import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Serializable snapshot of Mother-owned state that syncs read-only to a
/// paired Father device.
///
/// NOTE: Structured as a clean DTO so `LocalCoupleSyncRepository` can be
/// swapped directly for a Firebase Firestore or Supabase implementation later
/// without changing any UI screens or feature providers.
@immutable
class MotherSyncSnapshot {
  const MotherSyncSnapshot({
    required this.pairingCode,
    required this.inviteActive,
    required this.motherName,
    required this.activeStageName,
    required this.activeModeName,
    this.keyDateIso,
    this.irregularCycleMode = true,
    this.averageCycleLength = 28,
    this.periodEntries = const [],
    this.pregnancyDueDateIso,
    this.pregnancyLmpIso,
    this.milestoneNote,
    this.sharedReminderIds = const [],
    this.sharedReminders = const [],
    this.sharedSmartHint,
    this.sharedHintsHistory = const [],
    required this.updatedAtIso,
  });

  factory MotherSyncSnapshot.fromJson(Map<String, dynamic> json) {
    final rawIds = json['sharedReminderIds'];
    final rawSharedReminders = json['sharedReminders'];
    final rawPeriods = json['periodEntries'];
    final rawHintsHistory = json['sharedHintsHistory'];
    return MotherSyncSnapshot(
      pairingCode: (json['pairingCode'] as String? ?? '').trim().toUpperCase(),
      inviteActive: json['inviteActive'] as bool? ?? false,
      motherName: json['motherName'] as String? ?? '',
      activeStageName: json['activeStageName'] as String? ?? 'plan',
      activeModeName: json['activeModeName'] as String? ?? 'planningPregnancy',
      keyDateIso: json['keyDateIso'] as String?,
      irregularCycleMode: json['irregularCycleMode'] as bool? ?? true,
      averageCycleLength: json['averageCycleLength'] as int? ?? 28,
      periodEntries: rawPeriods is List
          ? rawPeriods
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList(growable: false)
          : const [],
      pregnancyDueDateIso: json['pregnancyDueDateIso'] as String?,
      pregnancyLmpIso: json['pregnancyLmpIso'] as String?,
      milestoneNote: json['milestoneNote'] as String?,
      sharedReminderIds: rawIds is List
          ? rawIds.whereType<String>().toList(growable: false)
          : const [],
      sharedReminders: rawSharedReminders is List
          ? rawSharedReminders
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList(growable: false)
          : const [],
      sharedSmartHint: json['sharedSmartHint'] is Map
          ? Map<String, dynamic>.from(json['sharedSmartHint'] as Map)
          : null,
      sharedHintsHistory: rawHintsHistory is List
          ? rawHintsHistory
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList(growable: false)
          : const [],
      updatedAtIso:
          json['updatedAtIso'] as String? ?? DateTime.now().toIso8601String(),
    );
  }

  final String pairingCode;
  final bool inviteActive;
  final String motherName;
  final String activeStageName;
  final String activeModeName;
  final String? keyDateIso;
  final bool irregularCycleMode;
  final int averageCycleLength;
  final List<Map<String, dynamic>> periodEntries;
  final String? pregnancyDueDateIso;
  final String? pregnancyLmpIso;
  final String? milestoneNote;
  final List<String> sharedReminderIds;
  final List<Map<String, dynamic>> sharedReminders;
  final Map<String, dynamic>? sharedSmartHint;
  final List<Map<String, dynamic>> sharedHintsHistory;
  final String updatedAtIso;

  DateTime? get keyDate =>
      keyDateIso == null ? null : DateTime.tryParse(keyDateIso!);

  DateTime? get pregnancyDueDate => pregnancyDueDateIso == null
      ? null
      : DateTime.tryParse(pregnancyDueDateIso!);

  DateTime? get pregnancyLmp =>
      pregnancyLmpIso == null ? null : DateTime.tryParse(pregnancyLmpIso!);

  MotherSyncSnapshot copyWith({
    String? pairingCode,
    bool? inviteActive,
    String? motherName,
    String? activeStageName,
    String? activeModeName,
    String? keyDateIso,
    bool clearKeyDate = false,
    bool? irregularCycleMode,
    int? averageCycleLength,
    List<Map<String, dynamic>>? periodEntries,
    String? pregnancyDueDateIso,
    bool clearPregnancyDueDate = false,
    String? pregnancyLmpIso,
    bool clearPregnancyLmp = false,
    String? milestoneNote,
    bool clearMilestoneNote = false,
    List<String>? sharedReminderIds,
    List<Map<String, dynamic>>? sharedReminders,
    Map<String, dynamic>? sharedSmartHint,
    bool clearSmartHint = false,
    List<Map<String, dynamic>>? sharedHintsHistory,
    String? updatedAtIso,
  }) {
    return MotherSyncSnapshot(
      pairingCode: pairingCode ?? this.pairingCode,
      inviteActive: inviteActive ?? this.inviteActive,
      motherName: motherName ?? this.motherName,
      activeStageName: activeStageName ?? this.activeStageName,
      activeModeName: activeModeName ?? this.activeModeName,
      keyDateIso: clearKeyDate ? null : (keyDateIso ?? this.keyDateIso),
      irregularCycleMode: irregularCycleMode ?? this.irregularCycleMode,
      averageCycleLength: averageCycleLength ?? this.averageCycleLength,
      periodEntries: periodEntries ?? this.periodEntries,
      pregnancyDueDateIso: clearPregnancyDueDate
          ? null
          : (pregnancyDueDateIso ?? this.pregnancyDueDateIso),
      pregnancyLmpIso: clearPregnancyLmp
          ? null
          : (pregnancyLmpIso ?? this.pregnancyLmpIso),
      milestoneNote: clearMilestoneNote
          ? null
          : (milestoneNote ?? this.milestoneNote),
      sharedReminderIds: sharedReminderIds ?? this.sharedReminderIds,
      sharedReminders: sharedReminders ?? this.sharedReminders,
      sharedSmartHint: clearSmartHint
          ? null
          : (sharedSmartHint ?? this.sharedSmartHint),
      sharedHintsHistory: sharedHintsHistory ?? this.sharedHintsHistory,
      updatedAtIso: updatedAtIso ?? DateTime.now().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'pairingCode': pairingCode,
    'inviteActive': inviteActive,
    'motherName': motherName,
    'activeStageName': activeStageName,
    'activeModeName': activeModeName,
    'keyDateIso': keyDateIso,
    'irregularCycleMode': irregularCycleMode,
    'averageCycleLength': averageCycleLength,
    'periodEntries': periodEntries,
    'pregnancyDueDateIso': pregnancyDueDateIso,
    'pregnancyLmpIso': pregnancyLmpIso,
    'milestoneNote': milestoneNote,
    'sharedReminderIds': sharedReminderIds,
    'sharedReminders': sharedReminders,
    'sharedSmartHint': sharedSmartHint,
    'sharedHintsHistory': sharedHintsHistory,
    'updatedAtIso': updatedAtIso,
  };
}

/// Repository boundary for Mother -> Father pairing & stage sync.
///
/// Replace `LocalCoupleSyncRepository` with a Firebase/Supabase implementation
/// later to enable live two-device internet sync without touching any UI code.
abstract class CoupleSyncRepository {
  /// Persists Mother's synced snapshot under `snapshot.pairingCode`.
  void saveSnapshotSync(MotherSyncSnapshot snapshot);

  /// Loads an active snapshot matching the 6-character pairing code, or `null`
  /// if no matching active snapshot exists locally.
  MotherSyncSnapshot? loadSnapshotByCodeSync(String code);

  /// Marks a pairing code as revoked and removes it from active lookup.
  void revokeCodeSync(String code);

  /// Async hydration helper for reading persisted snapshots from disk.
  Future<MotherSyncSnapshot?> loadSnapshotByCode(String code);
}

/// On-device `SharedPreferences`-backed implementation of [CoupleSyncRepository]
/// with an in-memory cache so synchronous Riverpod providers and tests work
/// immediately while persisting changes locally across app launches.
///
/// Swap this binding in `coupleSyncRepositoryProvider` when Firebase/Supabase
/// cloud sync is connected.
class LocalCoupleSyncRepository implements CoupleSyncRepository {
  static const String _keyPrefix = 'prenest_mother_sync_';
  static const String _revokedKeyPrefix = 'prenest_mother_sync_revoked_';

  final Map<String, MotherSyncSnapshot> _memory = {};
  final Set<String> _revokedCodes = {};

  static String _normalize(String code) => code.trim().toUpperCase();

  @override
  void saveSnapshotSync(MotherSyncSnapshot snapshot) {
    final code = _normalize(snapshot.pairingCode);
    if (code.length != 6) return;
    final normalized = snapshot.copyWith(pairingCode: code);
    _memory[code] = normalized;
    _revokedCodes.remove(code);
    _persistSave(code, normalized);
  }

  @override
  MotherSyncSnapshot? loadSnapshotByCodeSync(String code) {
    final clean = _normalize(code);
    if (clean.length != 6 || _revokedCodes.contains(clean)) return null;
    final snapshot = _memory[clean];
    if (snapshot == null || !snapshot.inviteActive) return null;
    return snapshot;
  }

  @override
  void revokeCodeSync(String code) {
    final clean = _normalize(code);
    if (clean.isEmpty) return;
    _memory.remove(clean);
    _revokedCodes.add(clean);
    _persistRevoke(clean);
  }

  @override
  Future<MotherSyncSnapshot?> loadSnapshotByCode(String code) async {
    final clean = _normalize(code);
    if (clean.length != 6) return null;
    if (_revokedCodes.contains(clean)) return null;
    final cached = _memory[clean];
    if (cached != null) return cached.inviteActive ? cached : null;

    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('$_revokedKeyPrefix$clean') == true) {
        _revokedCodes.add(clean);
        return null;
      }
      final raw = prefs.getString('$_keyPrefix$clean');
      if (raw == null || raw.isEmpty) return null;
      final parsed = MotherSyncSnapshot.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      if (!parsed.inviteActive) return null;
      _memory[clean] = parsed;
      return parsed;
    } catch (_) {
      return null;
    }
  }

  Future<void> _persistSave(String code, MotherSyncSnapshot snapshot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_revokedKeyPrefix$code');
      await prefs.setString('$_keyPrefix$code', jsonEncode(snapshot.toJson()));
    } catch (_) {
      // Keep in-memory cache working in tests/environments without platform channels.
    }
  }

  Future<void> _persistRevoke(String code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_keyPrefix$code');
      await prefs.setBool('$_revokedKeyPrefix$code', true);
    } catch (_) {
      // Keep in-memory revocation active in tests/environments without platform channels.
    }
  }
}

/// Provider for the couple sync repository.
/// Override this with a Firebase/Supabase repository later for live cloud sync.
final coupleSyncRepositoryProvider = Provider<CoupleSyncRepository>((ref) {
  return LocalCoupleSyncRepository();
});
