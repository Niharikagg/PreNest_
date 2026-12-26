import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../profile/profile_provider.dart';
import 'mode_selection_state.dart';

/// Maps [PreNestMode] to the JSON key in `assets/content/onboarding_mcqs.json`.
String mcqModeKey(PreNestMode mode) {
  switch (mode) {
    case PreNestMode.periodTracker:
      return 'period_tracker';
    case PreNestMode.planningPregnancy:
      return 'planning_pregnancy';
    case PreNestMode.pregnant:
      return 'pregnant';
    case PreNestMode.postpartum:
      return 'postpartum';
  }
}

/// Maps [UserRole] to the JSON key in `assets/content/onboarding_mcqs.json`.
String mcqRoleKey(UserRole role) => role.isFather ? 'father' : 'mother';

/// A single selectable option inside an onboarding MCQ.
@immutable
class McqOption {
  final String id;
  final String label;
  final String value;
  final String comfortMessage;

  const McqOption({
    required this.id,
    required this.label,
    required this.value,
    required this.comfortMessage,
  });

  factory McqOption.fromJson(Map<String, dynamic> json) {
    return McqOption(
      id: (json['id'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      value: (json['value'] as String?) ?? '',
      comfortMessage: (json['comfortMessage'] as String?) ?? '',
    );
  }
}

/// A single onboarding MCQ with 4 options and a structured [dataTag].
@immutable
class McqQuestion {
  final String id;
  final String dataTag;
  final String question;
  final String subtitle;
  final List<McqOption> options;

  const McqQuestion({
    required this.id,
    required this.dataTag,
    required this.question,
    required this.subtitle,
    required this.options,
  });

  factory McqQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = (json['options'] as List<dynamic>?) ?? const [];
    return McqQuestion(
      id: (json['id'] as String?) ?? '',
      dataTag: (json['dataTag'] as String?) ?? '',
      question: (json['question'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      options: rawOptions
          .whereType<Map<String, dynamic>>()
          .map(McqOption.fromJson)
          .toList(growable: false),
    );
  }
}

/// A saved structured answer for one onboarding MCQ.
@immutable
class McqAnswer {
  final UserRole role;
  final PreNestMode mode;
  final String questionId;
  final String dataTag;
  final String optionId;
  final String value;
  final String label;
  final bool isPrivate;
  final DateTime answeredAt;

  const McqAnswer({
    required this.role,
    required this.mode,
    required this.questionId,
    required this.dataTag,
    required this.optionId,
    required this.value,
    required this.label,
    required this.isPrivate,
    required this.answeredAt,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
    'role': mcqRoleKey(role),
    'mode': mcqModeKey(mode),
    'questionId': questionId,
    'dataTag': dataTag,
    'optionId': optionId,
    'value': value,
    'label': label,
    'isPrivate': isPrivate,
    'answeredAt': answeredAt.toIso8601String(),
  };

  factory McqAnswer.fromJson(Map<String, dynamic> json) {
    final roleStr = (json['role'] as String?) ?? 'mother';
    final modeStr = (json['mode'] as String?) ?? 'pregnant';
    final role = roleStr == 'father' ? UserRole.father : UserRole.mother;
    final mode = PreNestMode.values.firstWhere(
      (m) => mcqModeKey(m) == modeStr,
      orElse: () => PreNestMode.pregnant,
    );
    return McqAnswer(
      role: role,
      mode: mode,
      questionId: (json['questionId'] as String?) ?? '',
      dataTag: (json['dataTag'] as String?) ?? '',
      optionId: (json['optionId'] as String?) ?? '',
      value: (json['value'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      isPrivate: (json['isPrivate'] as bool?) ?? role.isFather,
      answeredAt:
          DateTime.tryParse((json['answeredAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

/// Optional route extras passed when navigating to `/onboarding/mcq` or
/// `/onboarding/questions`.
@immutable
class OnboardingMcqArgs {
  final UserRole role;
  final PreNestMode mode;
  final String? displayName;
  final DateTime? keyDate;
  final DateTime? bleedingEndDate;
  final int? averageCycleLength;
  final bool fromProfileSwitch;
  final String? returnTo;

  const OnboardingMcqArgs({
    required this.role,
    required this.mode,
    this.displayName,
    this.keyDate,
    this.bleedingEndDate,
    this.averageCycleLength,
    this.fromProfileSwitch = false,
    this.returnTo,
  });
}

/// Loads curated 10-question MCQ sets from `assets/content/onboarding_mcqs.json`.
class OnboardingMcqRepository {
  static const String assetPath = 'assets/content/onboarding_mcqs.json';

  static Map<String, dynamic>? _cachedRoot;

  static Future<List<McqQuestion>> loadQuestions({
    required UserRole role,
    required PreNestMode mode,
  }) async {
    final root = _cachedRoot ??= await _readAsset();
    final roleMap = root[mcqRoleKey(role)];
    if (roleMap is! Map<String, dynamic>) return const [];
    final rawList = roleMap[mcqModeKey(mode)];
    if (rawList is! List<dynamic>) return const [];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(McqQuestion.fromJson)
        .toList(growable: false);
  }

  static Future<Map<String, dynamic>> _readAsset() async {
    final raw = await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return const <String, dynamic>{};
  }
}
