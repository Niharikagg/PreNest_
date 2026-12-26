import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../profile/profile_provider.dart';
import 'mode_selection_state.dart';
import 'onboarding_mcq_models.dart';
import 'onboarding_persistence.dart';

/// Holds all structured onboarding MCQ answers, separated strictly by role.
/// Father's answers are always flagged `isPrivate = true` and are never
/// included in Mother's sync snapshots or Mother-scoped context helpers.
@immutable
class OnboardingMcqState {
  /// Nested map: roleKey -> modeKey -> dataTag -> [McqAnswer].
  final Map<String, Map<String, Map<String, McqAnswer>>> answers;

  /// Tracks completion timestamps keyed by `roleKey:modeKey`.
  final Map<String, DateTime> completedSets;

  /// Flat map of `questionId -> optionId` restored synchronously on startup.
  final Map<String, String> selectedOptionIdByQuestionId;

  /// Flat map of `dataTag -> value` restored synchronously on startup.
  final Map<String, String> valueByDataTag;

  final bool isHydrated;

  const OnboardingMcqState({
    this.answers = const {},
    this.completedSets = const {},
    this.selectedOptionIdByQuestionId = const {},
    this.valueByDataTag = const {},
    this.isHydrated = false,
  });

  /// Returns all saved answers for [role] and [mode] as a list.
  List<McqAnswer> allAnswersFor({
    required UserRole role,
    required PreNestMode mode,
  }) {
    final modeMap = answers[mcqRoleKey(role)]?[mcqModeKey(mode)];
    if (modeMap == null || modeMap.isEmpty) return const [];
    return modeMap.values.toList(growable: false);
  }

  /// Returns the saved answer for a specific role, mode, and `dataTag`.
  McqAnswer? answerFor({
    required UserRole role,
    required PreNestMode mode,
    required String dataTag,
  }) {
    return answers[mcqRoleKey(role)]?[mcqModeKey(mode)]?[dataTag];
  }

  /// Returns strictly role-scoped answers for [role] and [mode] as `dataTag -> value`.
  /// Father's private answers are never exposed when querying [UserRole.mother].
  Map<String, String> valuesFor({
    required UserRole role,
    required PreNestMode mode,
  }) {
    final modeMap = answers[mcqRoleKey(role)]?[mcqModeKey(mode)];
    if (modeMap == null || modeMap.isEmpty) return const {};
    return {for (final entry in modeMap.entries) entry.key: entry.value.value};
  }

  /// Returns a compact, strictly role-scoped summary suitable for `ai_provider.dart`.
  String aiContextSummary({required UserRole role, required PreNestMode mode}) {
    final modeMap = answers[mcqRoleKey(role)]?[mcqModeKey(mode)];
    if (modeMap == null || modeMap.isEmpty) return 'None';
    final pairs = modeMap.entries
        .map((e) => '${e.key}=${e.value.value}')
        .toList(growable: false);
    return pairs.join(', ');
  }

  bool isSetComplete({required UserRole role, required PreNestMode mode}) {
    return completedSets.containsKey('${mcqRoleKey(role)}:${mcqModeKey(mode)}');
  }

  OnboardingMcqState copyWith({
    Map<String, Map<String, Map<String, McqAnswer>>>? answers,
    Map<String, DateTime>? completedSets,
    Map<String, String>? selectedOptionIdByQuestionId,
    Map<String, String>? valueByDataTag,
    bool? isHydrated,
  }) {
    return OnboardingMcqState(
      answers: answers ?? this.answers,
      completedSets: completedSets ?? this.completedSets,
      selectedOptionIdByQuestionId:
          selectedOptionIdByQuestionId ?? this.selectedOptionIdByQuestionId,
      valueByDataTag: valueByDataTag ?? this.valueByDataTag,
      isHydrated: isHydrated ?? this.isHydrated,
    );
  }
}

/// Riverpod 3 Notifier managing onboarding MCQ answers with non-blocking
/// `SharedPreferences` persistence.
class OnboardingMcqNotifier extends Notifier<OnboardingMcqState> {
  static const String _prefsKey = 'prenest_onboarding_mcq_v1';

  @override
  OnboardingMcqState build() {
    final preloadedPrefs = _tryReadPreloadedPrefs();
    if (preloadedPrefs != null) {
      return _decodeFromPrefs(preloadedPrefs);
    }
    unawaited(_hydrateFromPrefs());
    return const OnboardingMcqState();
  }

  SharedPreferences? _tryReadPreloadedPrefs() {
    try {
      return ref.read(sharedPreferencesProvider);
    } catch (_) {
      return null;
    }
  }

  OnboardingMcqState _decodeFromPrefs(SharedPreferences prefs) {
    final loadedAnswers = <String, Map<String, Map<String, McqAnswer>>>{};
    final loadedCompleted = <String, DateTime>{};
    final selectedMap = <String, String>{};
    final tagsMap = <String, String>{};

    try {
      final flatSnap = OnboardingPersistenceService(prefs).readSnapshot();
      selectedMap.addAll(flatSnap.selectedOptionIdByQuestionId);
      tagsMap.addAll(flatSnap.valueByDataTag);
    } catch (_) {}

    try {
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final rawAnswers = decoded['answers'];
          if (rawAnswers is Map<String, dynamic>) {
            for (final roleEntry in rawAnswers.entries) {
              final roleVal = roleEntry.value;
              if (roleVal is! Map<String, dynamic>) continue;
              final modeMap = <String, Map<String, McqAnswer>>{};
              for (final modeEntry in roleVal.entries) {
                final modeVal = modeEntry.value;
                if (modeVal is! Map<String, dynamic>) continue;
                final tagMap = <String, McqAnswer>{};
                for (final tagEntry in modeVal.entries) {
                  final ansVal = tagEntry.value;
                  if (ansVal is Map<String, dynamic>) {
                    final parsed = McqAnswer.fromJson(ansVal);
                    tagMap[tagEntry.key] = parsed;
                    if (parsed.questionId.isNotEmpty &&
                        parsed.optionId.isNotEmpty) {
                      selectedMap[parsed.questionId] = parsed.optionId;
                    }
                    if (parsed.dataTag.isNotEmpty) {
                      tagsMap[parsed.dataTag] = parsed.value;
                    }
                  }
                }
                modeMap[modeEntry.key] = tagMap;
              }
              loadedAnswers[roleEntry.key] = modeMap;
            }
          }

          final rawCompleted = decoded['completedSets'];
          if (rawCompleted is Map<String, dynamic>) {
            for (final entry in rawCompleted.entries) {
              final dt = DateTime.tryParse(entry.value?.toString() ?? '');
              if (dt != null) {
                loadedCompleted[entry.key] = dt;
              }
            }
          }
        }
      }
    } catch (_) {}

    return OnboardingMcqState(
      answers: loadedAnswers,
      completedSets: loadedCompleted,
      selectedOptionIdByQuestionId: selectedMap,
      valueByDataTag: tagsMap,
      isHydrated: true,
    );
  }

  Future<void> _hydrateFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final decoded = _decodeFromPrefs(prefs);

      // Merge so any answers already saved before hydration completes are kept.
      final merged = _deepClone(decoded.answers);
      for (final r in state.answers.entries) {
        final targetRole = merged.putIfAbsent(
          r.key,
          () => <String, Map<String, McqAnswer>>{},
        );
        for (final m in r.value.entries) {
          final targetMode = targetRole.putIfAbsent(
            m.key,
            () => <String, McqAnswer>{},
          );
          targetMode.addAll(m.value);
        }
      }

      state = OnboardingMcqState(
        answers: merged,
        completedSets: {...decoded.completedSets, ...state.completedSets},
        selectedOptionIdByQuestionId: {
          ...decoded.selectedOptionIdByQuestionId,
          ...state.selectedOptionIdByQuestionId,
        },
        valueByDataTag: {...decoded.valueByDataTag, ...state.valueByDataTag},
        isHydrated: true,
      );
    } catch (_) {
      state = state.copyWith(isHydrated: true);
    }
  }

  /// Saves a single structured MCQ answer and wires relevant tags into app state.
  void saveAnswer({
    required UserRole role,
    required PreNestMode mode,
    required McqQuestion question,
    required McqOption option,
  }) {
    final roleKey = mcqRoleKey(role);
    final modeKey = mcqModeKey(mode);
    final answer = McqAnswer(
      role: role,
      mode: mode,
      questionId: question.id,
      dataTag: question.dataTag,
      optionId: option.id,
      value: option.value,
      label: option.label,
      // Father's answers are strictly private by default.
      isPrivate: role.isFather,
      answeredAt: DateTime.now(),
    );

    final next = _deepClone(state.answers);
    final roleMap = next.putIfAbsent(
      roleKey,
      () => <String, Map<String, McqAnswer>>{},
    );
    final modeMap = roleMap.putIfAbsent(modeKey, () => <String, McqAnswer>{});
    modeMap[question.dataTag] = answer;

    final nextSelected = {
      ...state.selectedOptionIdByQuestionId,
      question.id: option.id,
    };
    final nextTags = {...state.valueByDataTag, question.dataTag: option.value};

    state = state.copyWith(
      answers: next,
      selectedOptionIdByQuestionId: nextSelected,
      valueByDataTag: nextTags,
    );
    _wireTagIntoAppState(
      role: role,
      dataTag: question.dataTag,
      value: option.value,
    );
    unawaited(_persistToPrefs());
  }

  /// Marks the 10-question set complete for [role] + [mode].
  void markCompleted({required UserRole role, required PreNestMode mode}) {
    final key = '${mcqRoleKey(role)}:${mcqModeKey(mode)}';
    state = state.copyWith(
      completedSets: {...state.completedSets, key: DateTime.now()},
    );
    unawaited(_persistToPrefs());
  }

  /// Wires safe, relevant tags directly into existing providers.
  /// Never leaks Father's private answers into Mother's state.
  void _wireTagIntoAppState({
    required UserRole role,
    required String dataTag,
    required String value,
  }) {
    if (role.isMother && dataTag == 'cycle_regularity') {
      final isIrregular =
          value == 'somewhat_irregular' ||
          value == 'irregular' ||
          value == 'very_irregular' ||
          value == 'unsure';
      try {
        ref
            .read(modeSelectionProvider.notifier)
            .setIrregularCycleMode(isIrregular);
      } catch (_) {
        // Ignore if running in an isolated test container.
      }
    }
  }

  Map<String, Map<String, Map<String, McqAnswer>>> _deepClone(
    Map<String, Map<String, Map<String, McqAnswer>>> source,
  ) {
    return {
      for (final r in source.entries)
        r.key: {
          for (final m in r.value.entries)
            m.key: Map<String, McqAnswer>.from(m.value),
        },
    };
  }

  Future<void> _persistToPrefs() async {
    try {
      final prefs =
          _tryReadPreloadedPrefs() ?? await SharedPreferences.getInstance();
      final payload = <String, dynamic>{
        'answers': {
          for (final r in state.answers.entries)
            r.key: {
              for (final m in r.value.entries)
                m.key: {
                  for (final t in m.value.entries) t.key: t.value.toJson(),
                },
            },
        },
        'completedSets': {
          for (final e in state.completedSets.entries)
            e.key: e.value.toIso8601String(),
        },
      };
      await prefs.setString(_prefsKey, jsonEncode(payload));
      await prefs.setString(
        OnboardingPersistenceService.keyMcqSelectedJson,
        jsonEncode(state.selectedOptionIdByQuestionId),
      );
      await prefs.setString(
        OnboardingPersistenceService.keyMcqTagsJson,
        jsonEncode(state.valueByDataTag),
      );
    } catch (_) {
      // Never block UI if persistence is unavailable.
    }
  }

  /// Clears stored answers for a single role only.
  void clearRoleAnswers(UserRole role) {
    final next = _deepClone(state.answers)..remove(mcqRoleKey(role));
    final prefix = '${mcqRoleKey(role)}:';
    final nextCompleted = Map<String, DateTime>.from(state.completedSets)
      ..removeWhere((k, _) => k.startsWith(prefix));
    state = state.copyWith(answers: next, completedSets: nextCompleted);
    unawaited(_persistToPrefs());
  }

  /// Clears all stored MCQ answers and flat maps (used by Reset Onboarding).
  void clearAllAnswers() {
    state = const OnboardingMcqState(isHydrated: true);
    unawaited(_persistToPrefs());
  }
}

/// Global Riverpod 3 provider for structured onboarding MCQ answers.
final onboardingMcqProvider =
    NotifierProvider<OnboardingMcqNotifier, OnboardingMcqState>(() {
      return OnboardingMcqNotifier();
    });
