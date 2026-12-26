import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Immutable snapshot of locally persisted onboarding state hydrated from
/// [SharedPreferences] before the first route renders.
@immutable
class OnboardingPersistenceData {
  final bool onboardingCompleted;
  final String? userRole;
  final String displayName;
  final String? selectedMode;
  final bool irregularCycleMode;
  final Map<String, String> selectedOptionIdByQuestionId;
  final Map<String, String> valueByDataTag;

  const OnboardingPersistenceData({
    this.onboardingCompleted = false,
    this.userRole,
    this.displayName = '',
    this.selectedMode,
    this.irregularCycleMode = true,
    this.selectedOptionIdByQuestionId = const {},
    this.valueByDataTag = const {},
  });
}

/// Lightweight local persistence helper for PreNest onboarding state and
/// personalized 10-question MCQ answers.
class OnboardingPersistenceService {
  const OnboardingPersistenceService(this._prefs);

  final SharedPreferences? _prefs;

  static const String keyOnboardingCompleted = 'onboarding_completed';
  static const String keyUserRole = 'user_role';
  static const String keyDisplayName = 'display_name';
  static const String keySelectedMode = 'selected_mode';
  static const String keyIrregularCycleMode = 'irregular_cycle_mode';
  static const String keyMcqSelectedJson = 'onboarding_mcq_selected_json';
  static const String keyMcqTagsJson = 'onboarding_mcq_tags_json';

  Future<SharedPreferences?> _resolvePrefs() async {
    if (_prefs != null) return _prefs;
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  /// Synchronously reads the hydrated onboarding snapshot when [SharedPreferences]
  /// has been preloaded in `main()`.
  OnboardingPersistenceData readSnapshot() {
    final prefs = _prefs;
    if (prefs == null) return const OnboardingPersistenceData();

    return OnboardingPersistenceData(
      onboardingCompleted: prefs.getBool(keyOnboardingCompleted) ?? false,
      userRole: prefs.getString(keyUserRole),
      displayName: prefs.getString(keyDisplayName) ?? '',
      selectedMode: prefs.getString(keySelectedMode),
      irregularCycleMode: prefs.getBool(keyIrregularCycleMode) ?? true,
      selectedOptionIdByQuestionId: _decodeStringMap(
        prefs.getString(keyMcqSelectedJson),
      ),
      valueByDataTag: _decodeStringMap(prefs.getString(keyMcqTagsJson)),
    );
  }

  bool get isOnboardingCompleted =>
      _prefs?.getBool(keyOnboardingCompleted) ?? false;

  Future<void> setOnboardingCompleted(bool value) async {
    final prefs = await _resolvePrefs();
    await prefs?.setBool(keyOnboardingCompleted, value);
  }

  Future<void> setUserRole(String role) async {
    final prefs = await _resolvePrefs();
    final normalized = role.trim().toLowerCase() == 'father'
        ? 'father'
        : 'mother';
    await prefs?.setString(keyUserRole, normalized);
  }

  Future<void> setDisplayName(String name) async {
    final prefs = await _resolvePrefs();
    await prefs?.setString(keyDisplayName, name.trim());
  }

  Future<void> setSelectedMode(String modeName) async {
    final prefs = await _resolvePrefs();
    await prefs?.setString(keySelectedMode, modeName.trim());
  }

  Future<void> setIrregularCycleMode(bool enabled) async {
    final prefs = await _resolvePrefs();
    await prefs?.setBool(keyIrregularCycleMode, enabled);
  }

  Future<void> saveMcqSelectionMaps({
    required Map<String, String> selectedOptionIdByQuestionId,
    required Map<String, String> valueByDataTag,
  }) async {
    final prefs = await _resolvePrefs();
    if (prefs == null) return;
    await prefs.setString(
      keyMcqSelectedJson,
      jsonEncode(selectedOptionIdByQuestionId),
    );
    await prefs.setString(keyMcqTagsJson, jsonEncode(valueByDataTag));
  }

  /// Persists the complete core onboarding payload immediately.
  Future<void> saveAll({
    required bool onboardingCompleted,
    required String role,
    required String displayName,
    required String modeName,
    required bool irregularCycleMode,
    Map<String, String>? selectedOptionIdByQuestionId,
    Map<String, String>? valueByDataTag,
  }) async {
    final prefs = await _resolvePrefs();
    if (prefs == null) return;
    final normalizedRole = role.trim().toLowerCase() == 'father'
        ? 'father'
        : 'mother';
    await prefs.setBool(keyOnboardingCompleted, onboardingCompleted);
    await prefs.setString(keyUserRole, normalizedRole);
    await prefs.setString(keyDisplayName, displayName.trim());
    await prefs.setString(keySelectedMode, modeName.trim());
    await prefs.setBool(keyIrregularCycleMode, irregularCycleMode);
    if (selectedOptionIdByQuestionId != null) {
      await prefs.setString(
        keyMcqSelectedJson,
        jsonEncode(selectedOptionIdByQuestionId),
      );
    }
    if (valueByDataTag != null) {
      await prefs.setString(keyMcqTagsJson, jsonEncode(valueByDataTag));
    }
  }

  /// Clears all persisted onboarding keys (used only by explicit Reset Onboarding).
  Future<void> clearAll() async {
    final prefs = await _resolvePrefs();
    if (prefs == null) return;
    await prefs.remove(keyOnboardingCompleted);
    await prefs.remove(keyUserRole);
    await prefs.remove(keyDisplayName);
    await prefs.remove(keySelectedMode);
    await prefs.remove(keyIrregularCycleMode);
    await prefs.remove(keyMcqSelectedJson);
    await prefs.remove(keyMcqTagsJson);
    await prefs.remove('prenest_onboarding_mcq_v1');
  }

  static Map<String, String> _decodeStringMap(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return {
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value != null)
            entry.key as String: entry.value.toString(),
      };
    } catch (_) {
      return const {};
    }
  }
}

/// Preloaded [SharedPreferences] instance overridden in `main()` before `runApp`.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

/// Service for reading/writing onboarding persistence keys.
final onboardingPersistenceProvider = Provider<OnboardingPersistenceService>((
  ref,
) {
  return OnboardingPersistenceService(ref.watch(sharedPreferencesProvider));
});

/// Synchronously available snapshot of onboarding state at app startup.
final initialOnboardingSnapshotProvider = Provider<OnboardingPersistenceData>((
  ref,
) {
  return ref.watch(onboardingPersistenceProvider).readSnapshot();
});
