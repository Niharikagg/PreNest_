import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import 'cycle_tracker_provider.dart';
import 'pcos_lab_panel_provider.dart';
import 'pcos_self_check_provider.dart';

class CycleTrackerScreen extends ConsumerStatefulWidget {
  const CycleTrackerScreen({super.key});

  @override
  ConsumerState<CycleTrackerScreen> createState() => _CycleTrackerScreenState();
}

class _CycleTrackerScreenState extends ConsumerState<CycleTrackerScreen> {
  late TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    final state = ref.read(cycleTrackerProvider);
    _notesController = TextEditingController(text: state.hormoneNotes);
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  Future<void> _pickLastPeriodDates(
    BuildContext context,
    CycleTrackerState state,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var earliestDate = today.subtract(const Duration(days: 120));
    final periods = state.loggedPeriods;
    if (periods.length > 1) {
      final previousStart = periods[1].startDate;
      final afterPreviousStart = DateTime(
        previousStart.year,
        previousStart.month,
        previousStart.day,
      ).add(const Duration(days: 1));
      if (afterPreviousStart.isAfter(earliestDate)) {
        earliestDate = afterPreviousStart;
      }
    }
    final lastPeriodStart = DateTime(
      state.lastPeriodStartDate.year,
      state.lastPeriodStartDate.month,
      state.lastPeriodStartDate.day,
    );
    final initialStart = lastPeriodStart.isBefore(earliestDate)
        ? earliestDate
        : lastPeriodStart.isAfter(today)
        ? today
        : lastPeriodStart;
    final startDate = await showDatePicker(
      context: context,
      initialDate: initialStart,
      firstDate: earliestDate,
      lastDate: today,
      helpText: 'Select the first day of full bleeding',
    );
    if (startDate == null || !context.mounted) return;

    final currentEnd = state.lastPeriodEndDate;
    final normalizedEnd = currentEnd == null
        ? null
        : DateTime(currentEnd.year, currentEnd.month, currentEnd.day);
    final initialEnd =
        normalizedEnd != null &&
            !normalizedEnd.isBefore(startDate) &&
            !normalizedEnd.isAfter(today)
        ? normalizedEnd
        : startDate;
    final endDate = await showDatePicker(
      context: context,
      initialDate: initialEnd,
      firstDate: startDate,
      lastDate: today,
      helpText: 'Select the last day of full bleeding',
    );
    if (endDate != null && mounted) {
      ref
          .read(cycleTrackerProvider.notifier)
          .setLastPeriodDates(startDate: startDate, endDate: endDate);
    }
  }

  void _showDoctorVisitSummarySheet(
    BuildContext context,
    CycleTrackerState state,
  ) {
    final selfCheckState = ref.read(pcosSelfCheckProvider);
    final labPanelState = ref.read(pcosLabPanelProvider);
    final loggedLabs = labPanelState.loggedMarkers;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.88,
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.borderLight,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0F4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.assignment_ind_outlined,
                        color: AppTheme.warmRose,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Doctor Visit Summary',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textDark,
                            ),
                          ),
                          Text(
                            'Share these observations with your gynecologist',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 1. Cycle Baseline Section
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceMuted,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cycle Baseline',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildSummaryRow(
                        'Last Period Start',
                        _formatDate(state.lastPeriodStartDate),
                      ),
                      if (state.lastPeriodEndDate != null)
                        _buildSummaryRow(
                          'Last Period End',
                          _formatDate(state.lastPeriodEndDate!),
                        ),
                      _buildSummaryRow(
                        'Current Cycle Day',
                        'Day ${state.currentCycleDay}',
                      ),
                      _buildSummaryRow(
                        'Cycle Mode',
                        state.irregularCycleMode
                            ? 'Irregular / Flexible (PCOD/PCOS)'
                            : 'Regular (~${state.averageCycleLength} days)',
                      ),
                      _buildSummaryRow('Flow Intensity', state.flowIntensity),
                      _buildSummaryRow(
                        'Active Symptoms',
                        state.selectedSymptoms.isEmpty
                            ? 'None reported this cycle'
                            : state.selectedSymptoms.join(', '),
                      ),
                      if (state.hormoneNotes.isNotEmpty)
                        _buildSummaryRow(
                          'Hormone / Lab Notes',
                          state.hormoneNotes,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 2. PCOS Symptom Self-Check & Tailored Questions Section
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFECDD3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.checklist_rtl_rounded,
                            size: 18,
                            color: AppTheme.warmRose,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'PCOS Symptom Self-Check',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.warmRoseDark,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF0F4),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${selfCheckState.selectedCount} of ${selfCheckState.totalCount} flagged',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.warmRoseDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (selfCheckState.hasSelected) ...[
                        Text(
                          'Flagged Indicators: ${selfCheckState.selectedIds.map((id) {
                            final match = kPcosSelfCheckIndicators.where((i) => i.id == id);
                            return match.isNotEmpty ? match.first.title : id;
                          }).join('; ')}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textDark,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Questions to Ask Your Gynaecologist:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...selfCheckState.gynaecologistQuestions.map((q) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 5.0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '• ',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.warmRose,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    q,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.textDark,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ] else ...[
                        const Text(
                          'No specific PCOS self-check indicators flagged yet.',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 3. PCOS Hormone & Metabolic Lab Values Section
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF5F7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF99F6E4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.science_outlined,
                            size: 18,
                            color: AppTheme.primaryTeal,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'PCOS Lab Panel Values',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryTealDark,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFE9EF),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${loggedLabs.length} of ${labPanelState.totalCount} logged',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryTealDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (loggedLabs.isNotEmpty) ...[
                        ...loggedLabs.map((lab) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 130,
                                  child: Text(
                                    lab.name,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${lab.value} ${lab.activeUnit}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.textDark,
                                        ),
                                      ),
                                      Text(
                                        '(${lab.rangeStatusLabel})',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color:
                                              lab.rangeStatus ==
                                                  PcosRangeStatus.outsideRange
                                              ? const Color(0xFFD97706)
                                              : (lab.rangeStatus ==
                                                        PcosRangeStatus
                                                            .withinRange
                                                    ? const Color(0xFF059669)
                                                    : AppTheme.textMuted),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ] else ...[
                        const Text(
                          'No PCOS lab values logged yet.',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Clinical Note
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.medical_services_outlined,
                        color: Color(0xFFD97706),
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Informational only: PreNest does not diagnose conditions or prescribe medications. '
                          'If you experience sudden severe pelvic pain, unusually heavy bleeding (soaking >2 pads/hr), '
                          'or persistent cycle irregularities, please consult your healthcare provider promptly.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF92400E),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    context.push('/doctor-summary');
                  },
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text(
                    'Export One-Page Doctor Summary (PDF)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primaryTeal,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  IconData _getSymptomIcon(String symptom) {
    switch (symptom) {
      case 'Cramps':
        return Icons.bolt_rounded;
      case 'Bloating':
        return Icons.bubble_chart_rounded;
      case 'Fatigue':
        return Icons.bedtime_rounded;
      case 'Acne':
        return Icons.flare_rounded;
      case 'Mood shifts':
        return Icons.sentiment_neutral_rounded;
      case 'Pelvic discomfort':
        return Icons.healing_rounded;
      case 'Hair thinning':
        return Icons.spa_rounded;
      default:
        return Icons.check_circle_outline_rounded;
    }
  }

  Color _getSymptomAccent(String symptom) {
    switch (symptom) {
      case 'Cramps':
        return const Color(0xFFE11D48);
      case 'Bloating':
        return const Color(0xFF0284C7);
      case 'Fatigue':
        return const Color(0xFF7C3AED);
      case 'Acne':
        return const Color(0xFFD97706);
      case 'Mood shifts':
        return const Color(0xFFE83E62);
      case 'Pelvic discomfort':
        return const Color(0xFFBE123C);
      case 'Hair thinning':
        return const Color(0xFF059669);
      default:
        return AppTheme.warmRose;
    }
  }

  Color _getSymptomContainer(String symptom) {
    switch (symptom) {
      case 'Cramps':
        return const Color(0xFFFFF0F4);
      case 'Bloating':
        return const Color(0xFFE0F2FE);
      case 'Fatigue':
        return const Color(0xFFF3E8FF);
      case 'Acne':
        return const Color(0xFFFEF3C7);
      case 'Mood shifts':
        return const Color(0xFFFFE9EF);
      case 'Pelvic discomfort':
        return const Color(0xFFFFF1F2);
      case 'Hair thinning':
        return const Color(0xFFECFDF5);
      default:
        return const Color(0xFFFFF0F4);
    }
  }

  Widget _buildSymptomChip({
    required String symptom,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final icon = _getSymptomIcon(symptom);
    final accent = _getSymptomAccent(symptom);
    final container = _getSymptomContainer(symptom);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? container : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isSelected ? accent : AppTheme.borderLight,
              width: isSelected ? 1.5 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.12),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? accent : AppTheme.textMuted,
              ),
              const SizedBox(width: 7),
              Text(
                symptom,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? accent : AppTheme.textDark,
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 5),
                Icon(Icons.check_rounded, size: 14, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCycleDotTimeline(CycleTrackerState state) {
    final currentDay = state.currentCycleDay;
    final startDay = (currentDay - 4).clamp(1, 100);
    final dayWindow = List.generate(8, (i) => startDay + i);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF2F4).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFECDD3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: const [
                  Icon(
                    Icons.timeline_rounded,
                    size: 16,
                    color: AppTheme.warmRose,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Recent Cycle & Habit Days',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0F4),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Day $currentDay Active',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.warmRose,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: dayWindow.map((dayNum) {
              final isToday = dayNum == currentDay;
              final isPast = dayNum < currentDay;

              return Column(
                children: [
                  Text(
                    'D$dayNum',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
                      color: isToday
                          ? AppTheme.warmRoseDark
                          : AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: isToday ? 26 : 20,
                    height: isToday ? 26 : 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isToday
                          ? AppTheme.warmRose
                          : (isPast
                                ? const Color(0xFFFFF0F4)
                                : const Color(0xFFF1F5F9)),
                      border: Border.all(
                        color: isToday
                            ? AppTheme.warmRoseDark
                            : (isPast
                                  ? const Color(0xFFFDA4AF)
                                  : AppTheme.borderLight),
                        width: isToday ? 2 : 1,
                      ),
                      boxShadow: isToday
                          ? [
                              BoxShadow(
                                color: AppTheme.warmRose.withValues(alpha: 0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: isToday
                          ? const Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: Colors.white,
                            )
                          : (isPast
                                ? Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: AppTheme.warmRose,
                                      shape: BoxShape.circle,
                                    ),
                                  )
                                : null),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isToday ? 'Today' : (isPast ? 'Logged' : 'Est.'),
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                      color: isToday ? AppTheme.warmRose : AppTheme.textMuted,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cycleTrackerProvider);
    final notifier = ref.read(cycleTrackerProvider.notifier);
    final selfCheckState = ref.watch(pcosSelfCheckProvider);
    final labPanelState = ref.watch(pcosLabPanelProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Period Tracker & PCOD/PCOS Hub'),
        actions: [
          IconButton(
            icon: const Icon(Icons.summarize_outlined),
            tooltip: 'Doctor Visit Summary',
            onPressed: () => _showDoctorVisitSummarySheet(context, state),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Gentle Irregular-Cycle Reassurance Banner
                Card(
                  elevation: 0,
                  color: state.irregularCycleMode
                      ? const Color(0xFFFFF1F2)
                      : const Color(0xFFFFF5F7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: state.irregularCycleMode
                          ? const Color(0xFFFECDD3)
                          : const Color(0xFF99F6E4),
                      width: 1.2,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: state.irregularCycleMode
                                    ? const Color(0xFFFFF0F4)
                                    : const Color(0xFFFFE9EF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                state.irregularCycleMode
                                    ? Icons.favorite_border_rounded
                                    : Icons.calendar_today_rounded,
                                color: state.irregularCycleMode
                                    ? AppTheme.warmRose
                                    : AppTheme.primaryTeal,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    state.irregularCycleMode
                                        ? 'Stress-Free Irregular Cycle Mode'
                                        : 'Standard Cycle Window',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: state.irregularCycleMode
                                          ? AppTheme.warmRoseDark
                                          : AppTheme.primaryTealDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    state.irregularCycleMode
                                        ? 'Zero stressful "late" alerts • Flexible PCOD/PCOS tracking'
                                        : 'Estimated calendar prediction based on average',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: state.irregularCycleMode
                                          ? const Color(0xFF9F1239)
                                          : AppTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: state.irregularCycleMode,
                              activeThumbColor: AppTheme.warmRose,
                              onChanged: (val) {
                                notifier.setIrregularCycleMode(val);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.spa_outlined,
                                size: 16,
                                color: state.irregularCycleMode
                                    ? AppTheme.warmRose
                                    : AppTheme.primaryTeal,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  state.cycleReassuranceMessage,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade800,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Mode 1 Clinical PCOD/PCOS Action Cards
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => context.push('/pcos-self-check'),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: const Color(0xFFFECDD3),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.warmRose.withValues(
                                  alpha: 0.04,
                                ),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF0F4),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.checklist_rtl_rounded,
                                      color: AppTheme.warmRose,
                                      size: 20,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF0F4),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${selfCheckState.selectedCount} / ${selfCheckState.totalCount}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.warmRoseDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'PCOS Self-Check',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textDark,
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                '7 indicators & doctor questions',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () => context.push('/pcos-lab-panel'),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: const Color(0xFF99F6E4),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primaryTeal.withValues(
                                  alpha: 0.04,
                                ),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFE9EF),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.science_outlined,
                                      color: AppTheme.primaryTeal,
                                      size: 20,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFE9EF),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${labPanelState.loggedCount} / 10',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.primaryTealDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'PCOS Lab Panel',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textDark,
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                '10 metabolic & hormone markers',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 2. Cycle Metrics & Date Logging Card
                Card(
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: AppTheme.borderLight),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Cycle Summary',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.warmRose,
                                side: const BorderSide(
                                  color: Color(0xFFFECDD3),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: const Icon(Icons.edit_calendar, size: 16),
                              label: const Text(
                                'Log Period Dates',
                                style: TextStyle(fontSize: 11.5),
                              ),
                              onPressed: () =>
                                  _pickLastPeriodDates(context, state),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppTheme.borderLight,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Current Cycle Day',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppTheme.textMuted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Day ${state.currentCycleDay}',
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textDark,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Started ${_formatDate(state.lastPeriodStartDate)}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppTheme.borderLight,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Average Cycle Length',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppTheme.textMuted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${state.averageCycleLength} days',
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textDark,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      state.irregularCycleMode
                                          ? 'Flexible baseline'
                                          : 'Predictive mode',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // STEP 4: Lightweight Dot-Timeline Row showing recent cycle/habit days visually
                        _buildCycleDotTimeline(state),

                        const SizedBox(height: 16),
                        // Flow Intensity Selector
                        const Text(
                          'Flow Intensity',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: kFlowLevels.map((flow) {
                            final isSelected = state.flowIntensity == flow;
                            return ChoiceChip(
                              label: Text(flow),
                              selected: isSelected,
                              selectedColor: const Color(0xFFFFF0F4),
                              backgroundColor: AppTheme.scaffoldBg,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: isSelected
                                    ? AppTheme.warmRoseDark
                                    : AppTheme.textDark,
                              ),
                              side: BorderSide(
                                color: isSelected
                                    ? AppTheme.warmRose
                                    : AppTheme.borderLight,
                              ),
                              onSelected: (_) {
                                notifier.setFlowIntensity(flow);
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 3. PCOD / PCOS Symptom Tracking Chips (STEP 4: Pastel Icon Pill Chips)
                Card(
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: AppTheme.borderLight),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.healing_outlined,
                                  size: 20,
                                  color: AppTheme.warmRose,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'PCOD / PCOS Symptom Tracker',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            if (state.selectedSymptoms.isNotEmpty)
                              TextButton(
                                onPressed: notifier.clearSymptoms,
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                ),
                                child: const Text(
                                  'Clear',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Tap chips to log physical & hormonal signs observed during this cycle window.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // STEP 4: Rounded Pastel Icon Pill Chips
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: kAvailablePcosSymptoms.map((symptom) {
                            final isSelected = state.selectedSymptoms.contains(
                              symptom,
                            );
                            return _buildSymptomChip(
                              symptom: symptom,
                              isSelected: isSelected,
                              onTap: () {
                                notifier.toggleSymptom(symptom);
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 4. Hormone & Metabolic Lab Notes Card
                Card(
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: AppTheme.borderLight),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.biotech_outlined,
                              size: 20,
                              color: AppTheme.primaryTeal,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Hormone & Metabolic Lab Notes',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Keep record of baseline labs (e.g., TSH, Fasting Insulin, HbA1c, AMH, or USG findings).',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _notesController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            hintText: 'e.g., TSH: 2.1 mIU/L, HbA1c: 5.4%, Pelvic USG clear',
                            hintStyle: TextStyle(fontSize: 12),
                          ),
                          onChanged: (text) {
                            notifier.setHormoneNotes(text);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 5. Doctor Visit Summary Card & Action
                Card(
                  elevation: 0,
                  color: const Color(0xFFF8FAFC),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: AppTheme.borderLight),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFE9EF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.assignment_outlined,
                                color: AppTheme.primaryTeal,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Doctor Visit Summary',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: AppTheme.textDark,
                                    ),
                                  ),
                                  Text(
                                    'Summarizes your tracked symptoms & cycle data for your appointment.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.primaryTeal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          icon: const Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 18,
                          ),
                          label: const Text(
                            'Export One-Page Doctor Summary (PDF)',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onPressed: () => context.push('/doctor-summary'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          icon: const Icon(
                            Icons.description_outlined,
                            size: 18,
                          ),
                          label: const Text(
                            'Quick In-App Summary Sheet',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onPressed: () =>
                              _showDoctorVisitSummarySheet(context, state),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Gentle disclaimer footer
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 16,
                        color: AppTheme.textMuted,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Informational tracking tool only. PreNest does not diagnose PCOD/PCOS or provide medical prescriptions. '
                          'Always consult a qualified gynecologist or endocrinologist for clinical diagnosis, ultrasound evaluation, and treatment.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textMuted,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
