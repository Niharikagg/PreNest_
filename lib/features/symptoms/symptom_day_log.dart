import 'package:flutter/foundation.dart';

import '../stage/stage.dart';

enum SymptomTier { good, moderate, worse }

@immutable
class SymptomDayLog {
  const SymptomDayLog({
    required this.dateKey,
    required this.stage,
    required this.tier,
    required this.symptomIds,
    required this.hasRedFlag,
    required this.updatedAt,
    this.notes,
  });

  final String dateKey;
  final PregnancyStage stage;
  final SymptomTier tier;
  final List<String> symptomIds;
  final String? notes;
  final bool hasRedFlag;
  final DateTime updatedAt;

  static String dateKeyFor(DateTime date) {
    final local = DateTime(date.year, date.month, date.day);
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  Map<String, Object?> toJson() => {
    'dateKey': dateKey,
    'stage': stage.name,
    'tier': tier.name,
    'symptomIds': symptomIds,
    'notes': notes,
    'hasRedFlag': hasRedFlag,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory SymptomDayLog.fromJson(Map<String, Object?> json) {
    final dateKey = json['dateKey'];
    final stageName = json['stage'];
    final tierName = json['tier'];
    final rawIds = json['symptomIds'];
    final rawUpdatedAt = json['updatedAt'];
    final rawNotes = json['notes'];
    final rawHasRedFlag = json['hasRedFlag'];
    if (dateKey is! String ||
        stageName is! String ||
        tierName is! String ||
        rawIds is! List ||
        rawUpdatedAt is! String ||
        (rawNotes != null && rawNotes is! String) ||
        rawHasRedFlag is! bool) {
      throw const FormatException('Invalid saved symptom log.');
    }

    final date = DateTime.tryParse(dateKey);
    final updatedAt = DateTime.tryParse(rawUpdatedAt);
    if (date == null ||
        dateKey != dateKeyFor(date) ||
        updatedAt == null ||
        rawIds.any((id) => id is! String)) {
      throw const FormatException('Invalid saved symptom log fields.');
    }

    return SymptomDayLog(
      dateKey: dateKey,
      stage: PregnancyStage.values.byName(stageName),
      tier: SymptomTier.values.byName(tierName),
      symptomIds: List<String>.unmodifiable(rawIds.cast<String>()),
      notes: rawNotes as String?,
      hasRedFlag: rawHasRedFlag,
      updatedAt: updatedAt,
    );
  }
}
