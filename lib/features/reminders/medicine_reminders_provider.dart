import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../stage/stage.dart';

/// Storage key for locally persisted medicine & supplement reminders.
const String kMedicineRemindersPrefsKey = 'prenest_medicine_reminders_v1';

/// Short weekday labels indexed `1..7` (1 = Mon … 7 = Sun).
const List<String> kWeekdayShortLabels = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

/// Single-letter weekday chip labels indexed `1..7` (1 = Mon … 7 = Sun).
const List<String> kWeekdayChipLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// Normalizes a list of weekday ints to unique sorted values in `1..7`.
List<int> normalizeDaysOfWeek(Iterable<int> days) {
  final set = <int>{};
  for (final d in days) {
    if (d >= 1 && d <= 7) {
      set.add(d);
    }
  }
  final sorted = set.toList()..sort();
  return List.unmodifiable(sorted);
}

/// Formats a schedule frequency (`'daily'` or `'weekly'`) and [daysOfWeek]
/// into a compact display label such as `'Daily'` or `'Mon, Wed, Fri'`.
String formatFrequencySummary(String frequency, List<int> daysOfWeek) {
  if (frequency != 'weekly') return 'Daily';
  final normalized = normalizeDaysOfWeek(daysOfWeek);
  if (normalized.isEmpty || normalized.length == 7) return 'Daily';
  return normalized.map((d) => kWeekdayShortLabels[d - 1]).join(', ');
}

/// Presentation and data model for doctor-advised medicine and supplement reminders.
/// Non-prescriptive, non-dosing reminder for adherence and partner visibility.
@immutable
class MedicineReminder {
  final String id;
  final String name;
  final String scheduleLabel;
  final PregnancyStage? stageScope; // null represents 'all' stages
  final bool isSharedWithPartner;
  final bool takenToday;
  final String notes;
  final String partnerOwnerId; // 'primary_user', 'secondary_user', or 'all'
  final String category; // 'Medicine', 'Vaccine', or 'Checkup'
  final String forPartner; // 'Her', 'Him', or 'Baby'
  final DateTime? scheduledAt;
  final String frequency; // 'daily' or 'weekly'
  final List<int> daysOfWeek; // 1 = Mon … 7 = Sun (empty when 'daily')

  const MedicineReminder({
    required this.id,
    required this.name,
    required this.scheduleLabel,
    this.stageScope,
    this.isSharedWithPartner = true,
    this.takenToday = false,
    this.notes = '',
    this.partnerOwnerId = 'primary_user',
    this.category = 'Medicine',
    this.forPartner = 'Her',
    this.scheduledAt,
    this.frequency = 'daily',
    this.daysOfWeek = const [],
  });

  /// Compact frequency text (e.g., `'Daily'` or `'Mon, Wed, Fri'`).
  String get frequencySummary => formatFrequencySummary(frequency, daysOfWeek);

  /// Compact schedule label safe for both new and legacy reminders
  /// (e.g., `'Daily • 8:00 AM'` or `'Mon, Wed, Fri • 8:00 AM'`).
  String get displayScheduleLabel {
    final trimmed = scheduleLabel.trim();
    if (trimmed.isEmpty) return frequencySummary;
    if (trimmed.startsWith('Snoozed') ||
        trimmed.startsWith('Daily') ||
        trimmed.startsWith(frequencySummary)) {
      return trimmed;
    }
    if (category != 'Medicine') return trimmed;
    final hasDayPrefix = kWeekdayShortLabels.any(
      (day) => trimmed.startsWith('$day,') || trimmed.startsWith('$day '),
    );
    if (hasDayPrefix) return trimmed;
    return '$frequencySummary • $trimmed';
  }

  factory MedicineReminder.fromJson(Map<String, dynamic> json) {
    final stageName = json['stageScope'] as String?;
    final stage = stageName == null
        ? null
        : PregnancyStage.values.cast<PregnancyStage?>().firstWhere(
            (s) => s?.name == stageName,
            orElse: () => null,
          );
    final rawDate = json['scheduledAt'] as String?;
    final rawDays = json['daysOfWeek'];
    final parsedDays = rawDays is List
        ? normalizeDaysOfWeek(rawDays.whereType<num>().map((n) => n.toInt()))
        : const <int>[];
    final rawFrequency = json['frequency'] as String?;
    final normalizedFrequency =
        (rawFrequency == 'weekly' && parsedDays.isNotEmpty)
            ? 'weekly'
            : 'daily';
    return MedicineReminder(
      id:
          json['id'] as String? ??
          'med_${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? '',
      scheduleLabel: json['scheduleLabel'] as String? ?? '',
      stageScope: stage,
      isSharedWithPartner: json['isSharedWithPartner'] as bool? ?? true,
      takenToday: json['takenToday'] as bool? ?? false,
      notes: json['notes'] as String? ?? '',
      partnerOwnerId: json['partnerOwnerId'] as String? ?? 'primary_user',
      category: json['category'] as String? ?? 'Medicine',
      forPartner: json['forPartner'] as String? ?? 'Her',
      scheduledAt: rawDate == null ? null : DateTime.tryParse(rawDate),
      frequency: normalizedFrequency,
      daysOfWeek: normalizedFrequency == 'weekly' ? parsedDays : const [],
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'scheduleLabel': scheduleLabel,
    'stageScope': stageScope?.name,
    'isSharedWithPartner': isSharedWithPartner,
    'takenToday': takenToday,
    'notes': notes,
    'partnerOwnerId': partnerOwnerId,
    'category': category,
    'forPartner': forPartner,
    'scheduledAt': scheduledAt?.toIso8601String(),
    'frequency': frequency,
    'daysOfWeek': daysOfWeek,
  };

  MedicineReminder copyWith({
    String? id,
    String? name,
    String? scheduleLabel,
    PregnancyStage? stageScope,
    bool clearStageScope = false,
    bool? isSharedWithPartner,
    bool? takenToday,
    String? notes,
    String? partnerOwnerId,
    String? category,
    String? forPartner,
    DateTime? scheduledAt,
    String? frequency,
    List<int>? daysOfWeek,
  }) {
    return MedicineReminder(
      id: id ?? this.id,
      name: name ?? this.name,
      scheduleLabel: scheduleLabel ?? this.scheduleLabel,
      stageScope: clearStageScope ? null : (stageScope ?? this.stageScope),
      isSharedWithPartner: isSharedWithPartner ?? this.isSharedWithPartner,
      takenToday: takenToday ?? this.takenToday,
      notes: notes ?? this.notes,
      partnerOwnerId: partnerOwnerId ?? this.partnerOwnerId,
      category: category ?? this.category,
      forPartner: forPartner ?? this.forPartner,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      frequency: frequency ?? this.frequency,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MedicineReminder &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          scheduleLabel == other.scheduleLabel &&
          stageScope == other.stageScope &&
          isSharedWithPartner == other.isSharedWithPartner &&
          takenToday == other.takenToday &&
          notes == other.notes &&
          partnerOwnerId == other.partnerOwnerId &&
          category == other.category &&
          forPartner == other.forPartner &&
          scheduledAt == other.scheduledAt &&
          frequency == other.frequency &&
          listEquals(daysOfWeek, other.daysOfWeek);

  @override
  int get hashCode =>
      id.hashCode ^
      name.hashCode ^
      scheduleLabel.hashCode ^
      stageScope.hashCode ^
      isSharedWithPartner.hashCode ^
      takenToday.hashCode ^
      notes.hashCode ^
      partnerOwnerId.hashCode ^
      category.hashCode ^
      forPartner.hashCode ^
      scheduledAt.hashCode ^
      frequency.hashCode ^
      Object.hashAll(daysOfWeek);
}

/// Riverpod Notifier managing cross-stage medicine reminders, local persistence,
/// and partner sharing.
class MedicineRemindersNotifier extends Notifier<List<MedicineReminder>> {
  bool _hydrated = false;

  @override
  List<MedicineReminder> build() {
    if (!_hydrated) {
      _hydrated = true;
      unawaited(_loadFromPrefs());
    }
    return const [];
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kMedicineRemindersPrefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final loaded = decoded
          .whereType<Map<String, dynamic>>()
          .map(MedicineReminder.fromJson)
          .where((r) => r.name.isNotEmpty)
          .toList(growable: false);
      if (loaded.isEmpty) return;
      // Merge with any items added before async hydration completed.
      final byId = <String, MedicineReminder>{
        for (final item in loaded) item.id: item,
        for (final existing in state) existing.id: existing,
      };
      state = byId.values.toList(growable: false);
    } catch (_) {}
  }

  Future<void> _persist(List<MedicineReminder> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(items.map((r) => r.toJson()).toList());
      await prefs.setString(kMedicineRemindersPrefsKey, encoded);
    } catch (_) {}
  }

  /// Toggles the takenToday status for a reminder.
  void toggleTaken(String id) {
    state = [
      for (final reminder in state)
        if (reminder.id == id)
          reminder.copyWith(takenToday: !reminder.takenToday)
        else
          reminder,
    ];
    unawaited(_persist(state));
  }

  /// Toggles whether a reminder is shared with the partner.
  void toggleSharedWithPartner(String id) {
    state = [
      for (final reminder in state)
        if (reminder.id == id)
          reminder.copyWith(isSharedWithPartner: !reminder.isSharedWithPartner)
        else
          reminder,
    ];
    unawaited(_persist(state));
  }

  /// Adds a new doctor-advised reminder.
  void addReminder({
    required String name,
    required String scheduleLabel,
    PregnancyStage? stageScope,
    bool isSharedWithPartner = true,
    String notes = '',
    String partnerOwnerId = 'primary_user',
    String category = 'Medicine',
    String forPartner = 'Her',
    DateTime? scheduledAt,
    String frequency = 'daily',
    List<int> daysOfWeek = const [],
  }) {
    final normalizedDays = frequency == 'weekly'
        ? normalizeDaysOfWeek(daysOfWeek)
        : const <int>[];
    final normalizedFrequency =
        (frequency == 'weekly' && normalizedDays.isNotEmpty)
            ? 'weekly'
            : 'daily';
    final newReminder = MedicineReminder(
      id: 'med_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      scheduleLabel: scheduleLabel.trim(),
      stageScope: stageScope,
      isSharedWithPartner: isSharedWithPartner,
      takenToday: false,
      notes: notes.trim(),
      partnerOwnerId: partnerOwnerId,
      category: category,
      forPartner: forPartner,
      scheduledAt: scheduledAt,
      frequency: normalizedFrequency,
      daysOfWeek: normalizedFrequency == 'weekly' ? normalizedDays : const [],
    );

    state = [...state, newReminder];
    unawaited(_persist(state));
  }

  /// Snoozes a reminder by [minutes] and updates its displayed schedule time.
  void snoozeReminder(String id, {int minutes = 15}) {
    final target = DateTime.now().add(Duration(minutes: minutes));
    final h = target.hour % 12 == 0 ? 12 : target.hour % 12;
    final m = target.minute.toString().padLeft(2, '0');
    final suffix = target.hour >= 12 ? 'PM' : 'AM';
    state = [
      for (final reminder in state)
        if (reminder.id == id)
          reminder.copyWith(
            scheduledAt: target,
            scheduleLabel: 'Snoozed until $h:$m $suffix',
          )
        else
          reminder,
    ];
    unawaited(_persist(state));
  }

  /// Merges shared reminders coming from the couple sync repository.
  void mergeSyncedReminders(List<MedicineReminder> incoming) {
    if (incoming.isEmpty) return;
    final byId = <String, MedicineReminder>{
      for (final existing in state) existing.id: existing,
    };
    for (final item in incoming) {
      byId[item.id] = item;
    }
    state = byId.values.toList(growable: false);
    unawaited(_persist(state));
  }

  /// Deletes a reminder by ID.
  void deleteReminder(String id) {
    state = state.where((reminder) => reminder.id != id).toList();
    unawaited(_persist(state));
  }

  /// Resets daily completion status (e.g., at midnight).
  void resetDaily() {
    state = [
      for (final reminder in state) reminder.copyWith(takenToday: false),
    ];
    unawaited(_persist(state));
  }
}

/// Provider for medicine and supplement reminders.
final medicineRemindersProvider =
    NotifierProvider<MedicineRemindersNotifier, List<MedicineReminder>>(() {
      return MedicineRemindersNotifier();
    });
