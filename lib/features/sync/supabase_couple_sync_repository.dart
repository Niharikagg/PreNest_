import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';
import 'couple_sync_repository.dart';

/// Result returned when Father links with Mother's 6-character pairing code
/// via the Supabase `join_couple_by_code` RPC.
@immutable
class SupabaseCoupleLinkResult {
  const SupabaseCoupleLinkResult({
    required this.coupleId,
    required this.snapshot,
  });

  final String coupleId;
  final MotherSyncSnapshot snapshot;
}

/// Structured onboarding MCQ record synced to `public.onboarding_answers`.
@immutable
class OnboardingAnswerRecord {
  const OnboardingAnswerRecord({
    required this.questionId,
    required this.dataTag,
    required this.optionId,
    this.isPrivate = true,
    this.role,
    this.mode,
    this.coupleId,
  });

  final String questionId;
  final String dataTag;
  final String optionId;
  final bool isPrivate;
  final String? role;
  final String? mode;
  final String? coupleId;

  factory OnboardingAnswerRecord.fromJson(Map<String, dynamic> json) {
    return OnboardingAnswerRecord(
      questionId: (json['question_id'] as String?) ?? '',
      dataTag: (json['data_tag'] as String?) ?? '',
      optionId: (json['option_id'] as String?) ?? '',
      isPrivate: (json['is_private'] as bool?) ?? true,
      role: json['role'] as String?,
      mode: json['mode'] as String?,
      coupleId: json['couple_id'] as String?,
    );
  }
}

/// Supabase-backed implementation of [CoupleSyncRepository] with an embedded
/// [LocalCoupleSyncRepository] cache so synchronous callers keep working
/// immediately while changes persist and stream live via Supabase.
///
/// If [SupabaseConfig.isConfigured] is `false` or there is no active auth
/// session, every operation degrades safely to the local cache.
class SupabaseCoupleSyncRepository implements CoupleSyncRepository {
  SupabaseCoupleSyncRepository({
    SupabaseClient? client,
    LocalCoupleSyncRepository? localFallback,
  }) : _explicitClient = client,
       _localFallback = localFallback ?? LocalCoupleSyncRepository();

  final SupabaseClient? _explicitClient;
  final LocalCoupleSyncRepository _localFallback;

  String? _activeCoupleId;

  /// The Supabase `couples.id` UUID for the active paired/owned couple, if known.
  String? get activeCoupleId => _activeCoupleId;

  SupabaseClient? get _clientOrNull {
    if (_explicitClient != null) return _explicitClient;
    if (!SupabaseConfig.isConfigured) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static String _normalize(String code) => code.trim().toUpperCase();

  static String? _toDateOnlyString(DateTime? date) {
    if (date == null) return null;
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String? _isoDateToDateOnly(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    final parsed = DateTime.tryParse(iso);
    return _toDateOnlyString(parsed);
  }

  // ---------------------------------------------------------------------------
  // CoupleSyncRepository (synchronous + hydration contract)
  // ---------------------------------------------------------------------------

  @override
  void saveSnapshotSync(MotherSyncSnapshot snapshot) {
    _localFallback.saveSnapshotSync(snapshot);
    unawaited(
      createOrUpdateMotherCode(
        code: snapshot.pairingCode,
        motherName: snapshot.motherName,
        activeStageName: snapshot.activeStageName,
        activeModeName: snapshot.activeModeName,
        irregularCycleMode: snapshot.irregularCycleMode,
        averageCycleLength: snapshot.averageCycleLength,
        dueDate: snapshot.pregnancyDueDate ?? snapshot.keyDate,
        lmpDate: snapshot.pregnancyLmp,
        milestoneNote: snapshot.milestoneNote,
        sharedReminderIds: snapshot.sharedReminderIds,
        sharedSmartHint: snapshot.sharedSmartHint,
        periodEntries: snapshot.periodEntries,
      ),
    );
  }

  @override
  MotherSyncSnapshot? loadSnapshotByCodeSync(String code) {
    return _localFallback.loadSnapshotByCodeSync(code);
  }

  @override
  void revokeCodeSync(String code) {
    _localFallback.revokeCodeSync(code);
    unawaited(revokeCode(code));
  }

  @override
  Future<MotherSyncSnapshot?> loadSnapshotByCode(String code) async {
    final clean = _normalize(code);
    if (clean.length != 6) return null;

    final linkResult = await linkFatherWithCode(clean);
    if (linkResult != null) {
      return linkResult.snapshot;
    }

    return _localFallback.loadSnapshotByCode(clean);
  }

  // ---------------------------------------------------------------------------
  // Supabase cloud sync methods
  // ---------------------------------------------------------------------------

  /// Creates or updates Mother's active pairing code and synced metadata in
  /// `public.couples` (and pushes `period_entries` when provided).
  ///
  /// Returns the `couples.id` UUID on success, or `null` when offline /
  /// unconfigured.
  Future<String?> createOrUpdateMotherCode({
    required String code,
    String motherName = '',
    required String activeStageName,
    String activeModeName = 'planningPregnancy',
    bool irregularCycleMode = true,
    int averageCycleLength = 28,
    DateTime? dueDate,
    DateTime? lmpDate,
    String? milestoneNote,
    List<String> sharedReminderIds = const [],
    Map<String, dynamic>? sharedSmartHint,
    List<Map<String, dynamic>> periodEntries = const [],
  }) async {
    final clean = _normalize(code);
    if (clean.length != 6) return null;

    final client = _clientOrNull;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return null;

    try {
      final payload = <String, dynamic>{
        'mother_id': userId,
        'invite_code': clean,
        'invite_active': true,
        'mother_name': motherName.trim(),
        'active_stage': activeStageName,
        'active_mode': activeModeName,
        'irregular_cycle_mode': irregularCycleMode,
        'average_cycle_length': averageCycleLength.clamp(21, 60),
        'due_date': _toDateOnlyString(dueDate),
        'lmp_date': _toDateOnlyString(lmpDate),
        'milestone_note': milestoneNote,
        'shared_reminder_ids': sharedReminderIds,
        'shared_smart_hint': sharedSmartHint,
      };

      final existing = await client
          .from('couples')
          .select('id')
          .eq('mother_id', userId)
          .order('updated_at', ascending: false)
          .limit(1)
          .maybeSingle();

      final Map<String, dynamic> row;
      if (existing != null && existing['id'] is String) {
        row = await client
            .from('couples')
            .update(payload)
            .eq('id', existing['id'] as String)
            .select()
            .single();
      } else {
        row = await client.from('couples').insert(payload).select().single();
      }

      final coupleId = row['id'] as String?;
      if (coupleId != null) {
        _activeCoupleId = coupleId;
        if (periodEntries.isNotEmpty) {
          await pushPeriodEntries(
            coupleId: coupleId,
            periodEntries: periodEntries,
          );
        }
      }
      return coupleId;
    } catch (error) {
      debugPrint('Supabase createOrUpdateMotherCode failed: $error');
      return null;
    }
  }

  /// Marks an active pairing code as revoked (`invite_active = false`).
  Future<void> revokeCode(String code) async {
    final clean = _normalize(code);
    if (clean.isEmpty) return;

    final client = _clientOrNull;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return;

    try {
      await client
          .from('couples')
          .update(<String, dynamic>{'invite_active': false})
          .eq('mother_id', userId)
          .eq('invite_code', clean);
    } catch (error) {
      debugPrint('Supabase revokeCode failed: $error');
    }
  }

  /// Links Father's device to Mother's active pairing code via the
  /// `join_couple_by_code` RPC and returns Mother's synced snapshot.
  Future<SupabaseCoupleLinkResult?> linkFatherWithCode(String code) async {
    final clean = _normalize(code);
    if (clean.length != 6) return null;

    final client = _clientOrNull;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return null;

    try {
      final response = await client.rpc(
        'join_couple_by_code',
        params: <String, dynamic>{'code': clean},
      );

      final Map<String, dynamic>? coupleRow;
      if (response is Map<String, dynamic>) {
        coupleRow = response;
      } else if (response is Map) {
        coupleRow = Map<String, dynamic>.from(response);
      } else if (response is List &&
          response.isNotEmpty &&
          response.first is Map) {
        coupleRow = Map<String, dynamic>.from(response.first as Map);
      } else {
        coupleRow = null;
      }

      if (coupleRow == null) return null;
      final coupleId = coupleRow['id'] as String?;
      if (coupleId == null || coupleId.isEmpty) return null;

      _activeCoupleId = coupleId;
      final periods = await _fetchPeriodEntries(coupleId);
      final snapshot = _snapshotFromRow(coupleRow, periods: periods);
      _localFallback.saveSnapshotSync(snapshot);

      return SupabaseCoupleLinkResult(coupleId: coupleId, snapshot: snapshot);
    } catch (error) {
      debugPrint('Supabase linkFatherWithCode failed: $error');
      return null;
    }
  }

  /// Upserts Mother's logged period entries into `public.period_entries`.
  Future<void> pushPeriodEntries({
    required String coupleId,
    required List<Map<String, dynamic>> periodEntries,
  }) async {
    final client = _clientOrNull;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null || coupleId.isEmpty) return;

    try {
      final rows = <Map<String, dynamic>>[];
      for (final entry in periodEntries) {
        final startDate = _isoDateToDateOnly(entry['startDate'] as String?);
        if (startDate == null) continue;
        final endDate = _isoDateToDateOnly(entry['endDate'] as String?);
        final rawExcluded = entry['excludedDates'];
        final excludedDates = rawExcluded is List
            ? rawExcluded
                  .whereType<String>()
                  .map(_isoDateToDateOnly)
                  .whereType<String>()
                  .toList(growable: false)
            : const <String>[];

        rows.add(<String, dynamic>{
          'couple_id': coupleId,
          'owner_id': userId,
          'entry_key': entry['id'] as String?,
          'start_date': startDate,
          'end_date': endDate,
          'excluded_dates': excludedDates,
          'flow_intensity': entry['flowIntensity'] as String? ?? 'Medium',
        });
      }

      if (rows.isEmpty) return;

      await client
          .from('period_entries')
          .upsert(rows, onConflict: 'couple_id,owner_id,start_date');
    } catch (error) {
      debugPrint('Supabase pushPeriodEntries failed: $error');
    }
  }

  /// Upserts the signed-in user's profile in `public.profiles`.
  /// Safely no-ops when [SupabaseConfig.isConfigured] is false or offline.
  Future<void> upsertProfile({
    required String role,
    required String displayName,
    String preferredLang = 'en',
  }) async {
    if (!SupabaseConfig.isConfigured && _explicitClient == null) return;
    final client = _clientOrNull;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return;

    try {
      final normalizedRole = role.trim().toLowerCase() == 'father'
          ? 'father'
          : 'mother';
      await client.from('profiles').upsert(<String, dynamic>{
        'id': userId,
        'role': normalizedRole,
        'display_name': displayName.trim(),
        'preferred_lang': preferredLang.trim().isEmpty
            ? 'en'
            : preferredLang.trim(),
      }, onConflict: 'id');
    } catch (error) {
      debugPrint('Supabase upsertProfile failed: $error');
    }
  }

  /// Upserts the user's personalized onboarding MCQ answers into
  /// `public.onboarding_answers`.
  /// Safely no-ops when [SupabaseConfig.isConfigured] is false or offline.
  Future<void> upsertOnboardingAnswers({
    required String role,
    required String mode,
    required List<OnboardingAnswerRecord> answers,
  }) async {
    if (answers.isEmpty) return;
    if (!SupabaseConfig.isConfigured && _explicitClient == null) return;
    final client = _clientOrNull;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return;

    try {
      final normalizedRole = role.trim().toLowerCase() == 'father'
          ? 'father'
          : 'mother';
      final rows = answers
          .map(
            (answer) => <String, dynamic>{
              'user_id': userId,
              'couple_id': answer.coupleId ?? _activeCoupleId,
              'role': answer.role ?? normalizedRole,
              'mode': answer.mode ?? mode,
              'question_id': answer.questionId,
              'data_tag': answer.dataTag,
              'option_id': answer.optionId,
              'is_private': answer.isPrivate,
            },
          )
          .toList(growable: false);

      await client
          .from('onboarding_answers')
          .upsert(rows, onConflict: 'user_id,mode,question_id');
    } catch (error) {
      debugPrint('Supabase upsertOnboardingAnswers failed: $error');
    }
  }

  /// Fetches the signed-in user's saved onboarding answers from
  /// `public.onboarding_answers` so returning users can restore state when
  /// local storage is empty.
  Future<List<OnboardingAnswerRecord>> fetchOnboardingAnswers() async {
    if (!SupabaseConfig.isConfigured && _explicitClient == null) {
      return const [];
    }
    final client = _clientOrNull;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return const [];

    try {
      final rows = await client
          .from('onboarding_answers')
          .select(
            'question_id, data_tag, option_id, is_private, role, mode, couple_id',
          )
          .eq('user_id', userId);

      return rows.map(OnboardingAnswerRecord.fromJson).toList(growable: false);
    } catch (error) {
      debugPrint('Supabase fetchOnboardingAnswers failed: $error');
      return const [];
    }
  }

  /// Streams Mother's live snapshot from `public.couples` so Father's UI
  /// updates in real time when Mother edits her stage, period dates, or due date.
  Stream<MotherSyncSnapshot?> watchMotherSnapshot(String coupleId) {
    final client = _clientOrNull;
    if (client == null || coupleId.isEmpty) {
      return const Stream<MotherSyncSnapshot?>.empty();
    }

    return client
        .from('couples')
        .stream(primaryKey: const ['id'])
        .eq('id', coupleId)
        .asyncMap((rows) async {
          if (rows.isEmpty) return null;
          final coupleRow = rows.first;
          final periods = await _fetchPeriodEntries(coupleId);
          final snapshot = _snapshotFromRow(coupleRow, periods: periods);
          if (snapshot.inviteActive) {
            _localFallback.saveSnapshotSync(snapshot);
          }
          return snapshot;
        });
  }

  Future<List<Map<String, dynamic>>> _fetchPeriodEntries(
    String coupleId,
  ) async {
    final client = _clientOrNull;
    if (client == null) return const [];

    try {
      final rows = await client
          .from('period_entries')
          .select()
          .eq('couple_id', coupleId)
          .order('start_date', ascending: false);

      return rows
          .map(
            (row) => <String, dynamic>{
              'id': row['entry_key'] as String? ?? row['id'] as String?,
              'startDate': row['start_date'] as String?,
              'endDate': row['end_date'] as String?,
              'excludedDates':
                  (row['excluded_dates'] as List?)?.whereType<String>().toList(
                    growable: false,
                  ) ??
                  const <String>[],
              'flowIntensity': row['flow_intensity'] as String? ?? 'Medium',
            },
          )
          .toList(growable: false);
    } catch (error) {
      debugPrint('Supabase _fetchPeriodEntries failed: $error');
      return const [];
    }
  }

  MotherSyncSnapshot _snapshotFromRow(
    Map<String, dynamic> row, {
    List<Map<String, dynamic>> periods = const [],
  }) {
    final rawIds = row['shared_reminder_ids'];
    final rawHint = row['shared_smart_hint'];
    final dueDate = row['due_date'] as String?;
    final lmpDate = row['lmp_date'] as String?;

    return MotherSyncSnapshot(
      pairingCode: (row['invite_code'] as String? ?? '').trim().toUpperCase(),
      inviteActive: row['invite_active'] as bool? ?? false,
      motherName: row['mother_name'] as String? ?? '',
      activeStageName: row['active_stage'] as String? ?? 'plan',
      activeModeName: row['active_mode'] as String? ?? 'planningPregnancy',
      keyDateIso: dueDate ?? lmpDate,
      irregularCycleMode: row['irregular_cycle_mode'] as bool? ?? true,
      averageCycleLength: (row['average_cycle_length'] as num?)?.toInt() ?? 28,
      periodEntries: periods,
      pregnancyDueDateIso: dueDate,
      pregnancyLmpIso: lmpDate,
      milestoneNote: row['milestone_note'] as String?,
      sharedReminderIds: rawIds is List
          ? rawIds.whereType<String>().toList(growable: false)
          : const [],
      sharedSmartHint: rawHint is Map<String, dynamic>
          ? rawHint
          : (rawHint is Map ? Map<String, dynamic>.from(rawHint) : null),
      updatedAtIso:
          row['updated_at'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}
