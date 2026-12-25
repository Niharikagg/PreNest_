import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../profile/profile_provider.dart';
import 'mode_selection_state.dart';
import 'onboarding_mcq_models.dart';

/// Holds all structured onboarding MCQ answers, separated strictly by role.
/// Father's answers are always flagged `isPrivate = true` and are never
/// included in Mother's sync snapshots or Mother-scoped context helpers.
@immutable
class OnboardingMcqState {
  /// Nested map: roleKey -> modeKey -> dataTag -> [McqAnswer].
  final Map<String, Map<String, Map<String, McqAnswer>>> answers;

  /// Tracks completion timestamps keyed by `roleKey:modeKey`.
  final Map<String, DateTime> completedSets;

  final bool isHydrated;

  const OnboardingMcqState({
    this.answers = const {},
    this.completedSets = const {},
    this.isHydrated = false,
  });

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
    return {
      for (final entry in modeMap.entries) entry.key: entry.value.value,
    };
  }

  /// Returns a compact, strictly role-scoped summary suitable for `ai_provider.dart`.
  String aiContextSummary({
    required UserRole role,
    required PreNestMode mode,
  }) {
    final modeMap = answers[mcqRoleKey(role)]?[mcqModeKey(mode)];
    if (modeMap == null || modeMap.isEmpty) return 'None';
    final pairs = modeMap.entries
        .map((e) => '${e.key}=${e.value.value}')
        .toList(growable: false);
    return pairs.join(', ');
  }

  bool isSetComplete({
    required UserRole role,
    required PreNestMode mode,
  }) {
    return completedSets.containsKey('${mcqRoleKey(role)}:${mcqModeKey(mode)}');
  }

  OnboardingMcqState copyWith({
    Map<String, Map<String, Map<String, McqAnswer>>>? answers,
    Map<String, DateTime>? completedSets,
    bool? isHydrated,
  }) {
    return OnboardingMcqState(
      answers: answers ?? this.answers,
      completedSets: completedSets ?? this.completedSets,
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
    unawaited(_hydrateFromPrefs());
    return const OnboardingMcqState();
  }

  Future<void> _hydrateFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        state = state.copyWith(isHydrated: true);
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        state = state.copyWith(isHydrated: true);
        return;
      }

      final loadedAnswers = <String, Map<String, Map<String, McqAnswer>>>{};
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
                tagMap[tagEntry.key] = McqAnswer.fromJson(ansVal);
              }
            }
            modeMap[modeEntry.key] = tagMap;
          }
          loadedAnswers[roleEntry.key] = modeMap;
        }
      }

      final loadedCompleted = <String, DateTime>{};
      final rawCompleted = decoded['completedSets'];
      if (rawCompleted is Map<String, dynamic>) {
        for (final entry in rawCompleted.entries) {
          final dt = DateTime.tryParse(entry.value?.toString() ?? '');
          if (dt != null) {
            loadedCompleted[entry.key] = dt;
          }
        }
      }

      // Merge so any answers already saved before hydration completes are kept.
      final merged = _deepClone(loadedAnswers);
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
        completedSets: {
          ...loadedCompleted,
          ...state.completedSets,
        },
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
    final modeMap = roleMap.putIfAbsent(
      modeKey,
      () => <String, McqAnswer>{},
    );
    modeMap[question.dataTag] = answer;

    state = state.copyWith(answers: next);
    _wireTagIntoAppState(role: role, dataTag: question.dataTag, value: option.value);
    unawaited(_persistToPrefs());
  }

  /// Marks the 10-question set complete for [role] + [mode].
  void markCompleted({
    required UserRole role,
    required PreNestMode mode,
  }) {
    final key = '${mcqRoleKey(role)}:${mcqModeKey(mode)}';
    state = state.copyWith(
      completedSets: {
        ...state.completedSets,
        key: DateTime.now(),
      },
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
      final isIrregular = value == 'somewhat_irregular' ||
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
      final prefs = await SharedPreferences.getInstance();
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
}

/// Global Riverpod 3 provider for structured onboarding MCQ answers.
final onboardingMcqProvider =
    NotifierProvider<OnboardingMcqNotifier, OnboardingMcqState>(() {
  return OnboardingMcqNotifier();
});
