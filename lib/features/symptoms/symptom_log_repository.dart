import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contracts/app_metadata_store.dart';
import '../../core/di.dart';
import 'symptom_day_log.dart';

class SymptomLogRepository {
  SymptomLogRepository(this._store);

  static const _logPrefix = 'symptom_day_log:';
  final AppMetadataStore _store;

  Future<void> upsertLog(SymptomDayLog log) {
    final parsedDate = DateTime.tryParse(log.dateKey);
    if (parsedDate == null ||
        SymptomDayLog.dateKeyFor(parsedDate) != log.dateKey) {
      throw ArgumentError.value(log.dateKey, 'dateKey', 'Must use YYYY-MM-DD.');
    }
    return _store.writeAppMetadata(
      '$_logPrefix${log.dateKey}',
      jsonEncode(log.toJson()),
    );
  }

  Future<SymptomDayLog?> getLogForDate(DateTime date) async {
    final encoded = await _store.readAppMetadata(
      '$_logPrefix${SymptomDayLog.dateKeyFor(date)}',
    );
    if (encoded == null) return null;
    return SymptomDayLog.fromJson(
      Map<String, Object?>.from(jsonDecode(encoded) as Map),
    );
  }

  Future<List<SymptomDayLog>> getLogsInRange(
    DateTime start,
    DateTime end,
  ) async {
    final startKey = SymptomDayLog.dateKeyFor(start);
    final endKey = SymptomDayLog.dateKeyFor(end);
    if (startKey.compareTo(endKey) > 0) return const [];
    final values = await _readAll();
    return values
        .where(
          (log) =>
              log.dateKey.compareTo(startKey) >= 0 &&
              log.dateKey.compareTo(endKey) <= 0,
        )
        .toList(growable: false);
  }

  Future<List<SymptomDayLog>> getRecentLogs({int days = 30}) async {
    if (days < 1) {
      throw ArgumentError.value(days, 'days', 'Must be greater than zero.');
    }
    final today = DateTime.now();
    return getLogsInRange(today.subtract(Duration(days: days - 1)), today);
  }

  Future<List<SymptomDayLog>> getAllLogs() => _readAll();

  Future<List<SymptomDayLog>> _readAll() async {
    final rows = await _store.readAppMetadataByPrefix(_logPrefix);
    final logs = rows.values
        .map(
          (encoded) => SymptomDayLog.fromJson(
            Map<String, Object?>.from(jsonDecode(encoded) as Map),
          ),
        )
        .toList();
    logs.sort((left, right) => left.dateKey.compareTo(right.dateKey));
    return logs;
  }
}

final symptomLogRepositoryProvider = Provider<SymptomLogRepository>((ref) {
  return SymptomLogRepository(ref.watch(appMetadataStoreProvider));
});

class SymptomLogsNotifier extends AsyncNotifier<List<SymptomDayLog>> {
  @override
  Future<List<SymptomDayLog>> build() {
    return ref.watch(symptomLogRepositoryProvider).getAllLogs();
  }

  Future<void> saveLog(SymptomDayLog log) async {
    await ref.read(symptomLogRepositoryProvider).upsertLog(log);
    final current =
        state.asData?.value ??
        await ref.read(symptomLogRepositoryProvider).getAllLogs();
    final next = [
      for (final existing in current)
        if (existing.dateKey != log.dateKey) existing,
      log,
    ]..sort((left, right) => left.dateKey.compareTo(right.dateKey));
    state = AsyncData(next);
  }
}

final symptomLogsProvider =
    AsyncNotifierProvider<SymptomLogsNotifier, List<SymptomDayLog>>(
      SymptomLogsNotifier.new,
    );
