import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import 'symptom_checker_provider.dart';
import 'symptom_day_log.dart';
import 'symptom_log_repository.dart';

class SymptomDailyLogSection extends ConsumerStatefulWidget {
  const SymptomDailyLogSection({super.key});

  @override
  ConsumerState<SymptomDailyLogSection> createState() =>
      _SymptomDailyLogSectionState();
}

class _SymptomDailyLogSectionState
    extends ConsumerState<SymptomDailyLogSection> {
  final TextEditingController _notesController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  SymptomTier _tier = SymptomTier.good;
  final Set<String> _selectedSymptomIds = {};
  String? _hydratedDateKey;
  bool _isSaving = false;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime _weekStart(DateTime date) {
    final normalized = _dateOnly(date);
    return normalized.subtract(Duration(days: normalized.weekday - 1));
  }

  void _hydrateDate(DateTime date, List<SymptomDayLog> logs) {
    final normalized = _dateOnly(date);
    final key = SymptomDayLog.dateKeyFor(normalized);
    final log = _logForDate(logs, normalized);
    setState(() {
      _selectedDate = normalized;
      _hydratedDateKey = key;
      _tier = log?.tier ?? SymptomTier.good;
      _selectedSymptomIds
        ..clear()
        ..addAll(log?.symptomIds ?? const []);
      _notesController.text = log?.notes ?? '';
    });
    if (log != null) {
      ref.read(symptomCheckerProvider.notifier).setStage(log.stage);
    }
  }

  SymptomDayLog? _logForDate(List<SymptomDayLog> logs, DateTime date) {
    final key = SymptomDayLog.dateKeyFor(date);
    for (final log in logs) {
      if (log.dateKey == key) return log;
    }
    return null;
  }

  Future<void> _selectDate(DateTime date) async {
    final normalized = _dateOnly(date);
    if (normalized.isAfter(_dateOnly(DateTime.now()))) return;
    try {
      final logs = await ref.read(symptomLogsProvider.future);
      if (mounted) _hydrateDate(normalized, logs);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to load symptom history: $error')),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final today = _dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1900),
      lastDate: today,
      helpText: 'Choose a past or current day',
    );
    if (selected != null) await _selectDate(selected);
  }

  Future<void> _saveLog() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final stage = ref.read(symptomCheckerProvider).activeStage;
      final hasRedFlag = _selectedSymptomIds.any(
        (id) => kSymptomCatalog.any((item) => item.id == id && item.isRedFlag),
      );
      final log = SymptomDayLog(
        dateKey: SymptomDayLog.dateKeyFor(_selectedDate),
        stage: stage,
        tier: _tier,
        symptomIds: _selectedSymptomIds.toList()..sort(),
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        hasRedFlag: hasRedFlag,
        updatedAt: DateTime.now(),
      );
      await ref.read(symptomLogsProvider.notifier).saveLog(log);
      _hydratedDateKey = log.dateKey;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Daily symptom log saved securely.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to save symptom log: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _generateSummary() async {
    context.push('/doctor-summary');
  }

  Color _tierColor(SymptomTier tier, {bool redFlag = false}) {
    if (redFlag || tier == SymptomTier.worse) return AppTheme.errorRed;
    if (tier == SymptomTier.moderate) return const Color(0xFFD97706);
    return AppTheme.primaryTeal;
  }

  String _monthName(int month) => const [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ][month - 1];

  @override
  Widget build(BuildContext context) {
    final logsState = ref.watch(symptomLogsProvider);
    final logs = logsState.asData?.value ?? const <SymptomDayLog>[];
    final selectedDate = _dateOnly(_selectedDate);
    final selectedKey = SymptomDayLog.dateKeyFor(selectedDate);
    if (logsState.hasValue && _hydratedDateKey != selectedKey) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            SymptomDayLog.dateKeyFor(_selectedDate) == selectedKey &&
            _hydratedDateKey != selectedKey) {
          _hydrateDate(selectedDate, logs);
        }
      });
    }

    final today = _dateOnly(DateTime.now());
    final weekStart = _weekStart(selectedDate);
    final activeStage = ref.watch(symptomCheckerProvider).activeStage;
    final stageItems = kSymptomCatalog
        .where((item) => item.stage == activeStage)
        .toList(growable: false);
    final hasRedFlag = _selectedSymptomIds.any(
      (id) => stageItems.any((item) => item.id == id && item.isRedFlag),
    );
    final selectedLog = _logForDate(logs, _selectedDate);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Daily symptom log',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Choose date',
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_month_outlined),
            ),
          ],
        ),
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous week',
                      onPressed: () => _selectDate(
                        _selectedDate.subtract(const Duration(days: 7)),
                      ),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        '${_monthName(selectedDate.month)} ${selectedDate.year}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next week',
                      onPressed:
                          _weekStart(selectedDate)
                              .add(const Duration(days: 7))
                              .isAfter(_weekStart(today))
                          ? null
                          : () => _selectDate(
                              selectedDate.add(const Duration(days: 7)),
                            ),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                Row(
                  children: List.generate(7, (index) {
                    final date = weekStart.add(Duration(days: index));
                    final key = SymptomDayLog.dateKeyFor(date);
                    final log = _logForDate(logs, date);
                    final selected = key == selectedKey;
                    final isFuture = date.isAfter(today);
                    final color = log == null
                        ? AppTheme.borderLight
                        : _tierColor(log.tier, redFlag: log.hasRedFlag);
                    return Expanded(
                      child: Opacity(
                        opacity: isFuture ? 0.35 : 1,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: isFuture ? null : () => _selectDate(date),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Column(
                              children: [
                                Text(
                                  const [
                                    'M',
                                    'T',
                                    'W',
                                    'T',
                                    'F',
                                    'S',
                                    'S',
                                  ][index],
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  width: 30,
                                  height: 30,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppTheme.primaryTealLight
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                    border: selected
                                        ? Border.all(
                                            color: AppTheme.primaryTeal,
                                          )
                                        : null,
                                  ),
                                  child: Text(
                                    '${date.day}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: selected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: AppTheme.textDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
        if (logsState.hasError)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Saved symptom history could not be loaded: ${logsState.error}',
              style: const TextStyle(color: AppTheme.errorRed, fontSize: 12),
            ),
          ),
        const SizedBox(height: 10),
        Text(
          selectedDate == today
              ? 'Today • ${SymptomDayLog.dateKeyFor(selectedDate)}'
              : SymptomDayLog.dateKeyFor(selectedDate),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppTheme.textDark,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          selectedLog == null
              ? 'No log saved for this day yet.'
              : 'Saved entry • updated ${selectedLog.updatedAt.toLocal()}',
          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 10),
        const Text(
          'How did this day feel?',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: SymptomTier.values.map((tier) {
            final label = switch (tier) {
              SymptomTier.good => 'Good',
              SymptomTier.moderate => 'Medium',
              SymptomTier.worse => 'Worse',
            };
            return ChoiceChip(
              label: Text(label),
              selected: _tier == tier,
              selectedColor: _tierColor(tier).withValues(alpha: 0.15),
              onSelected: (_) => setState(() => _tier = tier),
            );
          }).toList(),
        ),
        const SizedBox(height: 4),
        const Text(
          'This is your own day rating, not a medical assessment or a safety check.',
          style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
        ),
        if (hasRedFlag) ...[
          const SizedBox(height: 10),
          Card(
            color: const Color(0xFFFFF1F2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFFCA5A5)),
            ),
            child: ListTile(
              leading: const Icon(
                Icons.emergency_rounded,
                color: AppTheme.errorRed,
              ),
              title: const Text(
                'Urgent care guidance',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF991B1B),
                ),
              ),
              subtitle: const Text(
                'A red-flag item is selected. Open Danger Signs for guidance.',
                style: TextStyle(fontSize: 11, color: Color(0xFF7F1D1D)),
              ),
              trailing: const Icon(
                Icons.arrow_forward,
                color: AppTheme.errorRed,
              ),
              onTap: () => context.push('/danger-signs'),
            ),
          ),
        ],
        const SizedBox(height: 12),
        const Text(
          'Symptoms for this day',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: stageItems.map((item) {
            final selected = _selectedSymptomIds.contains(item.id);
            return FilterChip(
              label: Text(item.title),
              selected: selected,
              avatar: item.isRedFlag
                  ? const Icon(Icons.warning_amber_rounded, size: 15)
                  : null,
              selectedColor: item.isRedFlag
                  ? const Color(0xFFFFE4E6)
                  : AppTheme.primaryTealLight,
              onSelected: (value) => setState(() {
                if (value) {
                  _selectedSymptomIds.add(item.id);
                } else {
                  _selectedSymptomIds.remove(item.id);
                }
              }),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _notesController,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: 'Optional notes',
            hintText: 'Add context you want included in your visit summary',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _isSaving ? null : _saveLog,
          icon: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(_isSaving ? 'Saving…' : 'Save Daily Log'),
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.primaryTeal,
            padding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _generateSummary,
          icon: const Icon(Icons.summarize_outlined),
          label: const Text('Generate Summary'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.warmRoseDark,
            side: const BorderSide(color: AppTheme.warmRose),
            padding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
      ],
    );
  }
}
