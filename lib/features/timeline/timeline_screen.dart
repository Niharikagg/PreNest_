import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/l10n/tts_service.dart';
import '../../core/models/medical_report.dart';
import '../cycle/cycle_tracker_provider.dart';
import '../couple/partner_story_cards.dart';
import '../insights/mood_state_insight_card.dart';
import '../onboarding/entry_state.dart';
import '../onboarding/mode_selection_state.dart';
import '../postpartum/postpartum_provider.dart';
import '../profile/profile_provider.dart';
import '../records/records_provider.dart';
import '../stage/checklist_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';
import '../trends/reference_range.dart';
import '../trends/trend_models.dart';

part 'widgets/timeline_calendar.dart';
part 'widgets/timeline_hero_card.dart';
part 'widgets/timeline_checklist_card.dart';
part 'widgets/timeline_explore_section.dart';
part 'widgets/timeline_more_tools.dart';
part 'widgets/timeline_lab_trend_card.dart';

/// Presentation model for mode-specific quick access shortcut cards.
class ModeShortcutItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final Color containerColor;
  final String route;

  const ModeShortcutItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.containerColor,
    required this.route,
  });
}

class TimelineScreen extends ConsumerStatefulWidget {
  const TimelineScreen({super.key});

  @override
  ConsumerState<TimelineScreen> createState() => _TimelineScreenState();

  static Color _getStageAccentColor(PregnancyStage stage) {
    switch (stage) {
      case PregnancyStage.plan:
        return AppTheme.primaryTeal;
      case PregnancyStage.trying:
        return AppTheme.floRed;
      case PregnancyStage.pregnancy:
        return AppTheme.warmRose;
      case PregnancyStage.postpartum:
        return AppTheme.primaryTealDark;
    }
  }

  static List<ModeShortcutItem> _getShortcutsForMode(
    PreNestMode mode,
    AppLanguage lang,
  ) {
    switch (mode) {
      case PreNestMode.periodTracker:
        return [
          ModeShortcutItem(
            title: AppStrings.t('Scan a Report', lang),
            subtitle: 'Capture PDF or image for OCR',
            icon: Icons.document_scanner_outlined,
            accentColor: const Color(0xFFC43255),
            containerColor: const Color(0xFFFFF0F4),
            route: '/scan',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Cycle & PCOS Hub', lang),
            subtitle: 'Irregular mode & symptoms',
            icon: Icons.water_drop_rounded,
            accentColor: const Color(0xFFE83E62),
            containerColor: const Color(0xFFFFE9EF),
            route: '/cycle',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Symptom Checker', lang),
            subtitle: 'Discomforts & red flags',
            icon: Icons.health_and_safety_rounded,
            accentColor: const Color(0xFFFF5C7C),
            containerColor: const Color(0xFFFFF0F4),
            route: '/symptom-checker',
          ),
          ModeShortcutItem(
            title: AppStrings.t('PCOS Self-Check', lang),
            subtitle: 'Rule-based check',
            icon: Icons.checklist_rtl_rounded,
            accentColor: const Color(0xFFE83E62),
            containerColor: const Color(0xFFFFE9EF),
            route: '/pcos-self-check',
          ),
          ModeShortcutItem(
            title: AppStrings.t('PCOS Lab Panel', lang),
            subtitle: '10 clinical markers',
            icon: Icons.biotech_rounded,
            accentColor: const Color(0xFFC43255),
            containerColor: const Color(0xFFFFECF1),
            route: '/pcos-lab-panel',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Vitals Log', lang),
            subtitle: 'Flow, BBT & vitals',
            icon: Icons.monitor_heart,
            accentColor: const Color(0xFFE56B84),
            containerColor: const Color(0xFFFFF0F4),
            route: '/vitals',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Trends', lang),
            subtitle: 'Cycle & hormone trends',
            icon: Icons.insights_rounded,
            accentColor: const Color(0xFFD95B72),
            containerColor: const Color(0xFFFFE9EF),
            route: '/trends',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Doctor Summary', lang),
            subtitle: 'One-page PDF & talking points',
            icon: Icons.picture_as_pdf_rounded,
            accentColor: const Color(0xFFC43255),
            containerColor: const Color(0xFFFFF0F4),
            route: '/doctor-summary',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Danger Signs', lang),
            subtitle: AppStrings.t('Critical triage & 108 dispatch', lang),
            icon: Icons.warning_amber_rounded,
            accentColor: const Color(0xFFE11D48),
            containerColor: const Color(0xFFFFE4E8),
            route: '/danger-signs',
          ),
        ];

      case PreNestMode.planningPregnancy:
        return [
          ModeShortcutItem(
            title: AppStrings.t('Planning Hub', lang),
            subtitle: 'Readiness, habits & tests',
            icon: Icons.spa_rounded,
            accentColor: const Color(0xFFFF5C7C),
            containerColor: const Color(0xFFFFE9EF),
            route: '/planning',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Symptom Checker', lang),
            subtitle: 'Preconception comfort & signs',
            icon: Icons.health_and_safety_rounded,
            accentColor: const Color(0xFFE56B84),
            containerColor: const Color(0xFFFFF0F4),
            route: '/symptom-checker',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Vitals Log', lang),
            subtitle: 'Preconception health',
            icon: Icons.monitor_heart,
            accentColor: const Color(0xFFE83E62),
            containerColor: const Color(0xFFFFE9EF),
            route: '/vitals',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Records', lang),
            subtitle: 'Preconception labs & tests',
            icon: Icons.folder_shared_rounded,
            accentColor: const Color(0xFFD95B72),
            containerColor: const Color(0xFFFFECF1),
            route: '/records',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Doctor Summary', lang),
            subtitle: 'One-page PDF & talking points',
            icon: Icons.picture_as_pdf_rounded,
            accentColor: const Color(0xFFC43255),
            containerColor: const Color(0xFFFFF0F4),
            route: '/doctor-summary',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Danger Signs', lang),
            subtitle: AppStrings.t('Critical triage & 108 dispatch', lang),
            icon: Icons.warning_amber_rounded,
            accentColor: const Color(0xFFE11D48),
            containerColor: const Color(0xFFFFE4E8),
            route: '/danger-signs',
          ),
        ];

      case PreNestMode.pregnant:
        return [
          ModeShortcutItem(
            title: AppStrings.t('ANC Planner', lang),
            subtitle: '4+ visits & IFA/calcium',
            icon: Icons.event_note_rounded,
            accentColor: const Color(0xFFFF5C7C),
            containerColor: const Color(0xFFFFE9EF),
            route: '/anc-planner',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Symptom Checker', lang),
            subtitle: 'Trimester comfort & red flags',
            icon: Icons.health_and_safety_rounded,
            accentColor: const Color(0xFFE56B84),
            containerColor: const Color(0xFFFFF0F4),
            route: '/symptom-checker',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Contraction Timer', lang),
            subtitle: '5-1-1 labor tracking',
            icon: Icons.timer_outlined,
            accentColor: const Color(0xFFE83E62),
            containerColor: const Color(0xFFFFE9EF),
            route: '/contraction-timer',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Kick Counter', lang),
            subtitle: '10 kicks in 2h timer',
            icon: Icons.touch_app_rounded,
            accentColor: const Color(0xFFD95B72),
            containerColor: const Color(0xFFFFECF1),
            route: '/kick-counter',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Birth Plan', lang),
            subtitle: 'Facility, bag & JSY/PMMVY',
            icon: Icons.assignment_turned_in_rounded,
            accentColor: const Color(0xFFC43255),
            containerColor: const Color(0xFFFFF0F4),
            route: '/birth-plan',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Doctor Summary', lang),
            subtitle: 'One-page PDF & talking points',
            icon: Icons.picture_as_pdf_rounded,
            accentColor: const Color(0xFFFF5C7C),
            containerColor: const Color(0xFFFFE9EF),
            route: '/doctor-summary',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Danger Signs', lang),
            subtitle: AppStrings.t('Critical triage & 108 dispatch', lang),
            icon: Icons.warning_amber_rounded,
            accentColor: const Color(0xFFE11D48),
            containerColor: const Color(0xFFFFE4E8),
            route: '/danger-signs',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Vitals Log', lang),
            subtitle: AppStrings.t('Track BP & weight metrics', lang),
            icon: Icons.monitor_heart,
            accentColor: const Color(0xFFE56B84),
            containerColor: const Color(0xFFFFF0F4),
            route: '/vitals',
          ),
        ];

      case PreNestMode.postpartum:
        return [
          ModeShortcutItem(
            title: AppStrings.t('Postpartum Care', lang),
            subtitle: 'EPDS, Recovery & UIP',
            icon: Icons.favorite_rounded,
            accentColor: const Color(0xFFE83E62),
            containerColor: const Color(0xFFFFE9EF),
            route: '/postpartum',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Symptom Checker', lang),
            subtitle: 'Recovery discomforts & red flags',
            icon: Icons.health_and_safety_rounded,
            accentColor: const Color(0xFFFF5C7C),
            containerColor: const Color(0xFFFFF0F4),
            route: '/symptom-checker',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Doctor Summary', lang),
            subtitle: 'One-page PDF & talking points',
            icon: Icons.picture_as_pdf_rounded,
            accentColor: const Color(0xFFC43255),
            containerColor: const Color(0xFFFFE9EF),
            route: '/doctor-summary',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Danger Signs', lang),
            subtitle: 'Postnatal red-flag signs',
            icon: Icons.warning_amber_rounded,
            accentColor: const Color(0xFFE11D48),
            containerColor: const Color(0xFFFFE4E8),
            route: '/danger-signs',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Vitals Log', lang),
            subtitle: 'Maternal recovery vitals',
            icon: Icons.monitor_heart,
            accentColor: const Color(0xFFE56B84),
            containerColor: const Color(0xFFFFF0F4),
            route: '/vitals',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Records', lang),
            subtitle: 'Newborn UIP vaccines & card',
            icon: Icons.vaccines_rounded,
            accentColor: const Color(0xFFD95B72),
            containerColor: const Color(0xFFFFECF1),
            route: '/records',
          ),
        ];
    }
  }

  static String _getPartnerSupportCue(PreNestMode mode) {
    switch (mode) {
      case PreNestMode.periodTracker:
        return 'Daily Partner Cue: Offer a warm soothing tea and extra emotional space today.';
      case PreNestMode.planningPregnancy:
        return 'Daily Partner Cue: Check in on shared hydration and folic acid habit streaks tonight.';
      case PreNestMode.pregnant:
        return 'Daily Partner Cue: Offer a gentle foot massage; baby is hearing outside voices now!';
      case PreNestMode.postpartum:
        return 'Daily Partner Cue: Take the next burping & soothing shift so she gets restful uninterrupted sleep.';
    }
  }

  static String _getGestationalMilestoneTitle(
    PreNestMode mode,
    CycleTrackerState cycle,
    PostpartumState postpartumState,
  ) {
    switch (mode) {
      case PreNestMode.periodTracker:
        return 'Cycle Day ${cycle.currentCycleDay}';
      case PreNestMode.planningPregnancy:
        return 'Preconception Prep';
      case PreNestMode.pregnant:
        return '17 weeks, 1 day';
      case PreNestMode.postpartum:
        return 'Postpartum Week ${postpartumState.postpartumWeek}';
    }
  }

  static String _getGestationalMilestoneSubtitle(
    PreNestMode mode,
    ModeSelectionState modeState,
    CycleTrackerState cycle,
    PostpartumState postpartumState,
  ) {
    switch (mode) {
      case PreNestMode.periodTracker:
        return modeState.irregularCycleMode
            ? 'Cycle Day ${cycle.currentCycleDay} • Irregular Mode On'
            : 'Cycle Day ${cycle.currentCycleDay} • ${cycle.currentCyclePhase}';
      case PreNestMode.planningPregnancy:
        return 'Fertility Readiness & Micronutrient Baselines';
      case PreNestMode.pregnant:
        return 'Pregnancy Day 120 • Second Trimester';
      case PreNestMode.postpartum:
        return 'Baby is ${postpartumState.babyAgeInDays} days old • ${postpartumState.birthType}';
    }
  }

  static Widget _getGestationalBadge(
    PreNestMode mode,
    Color stageColor, {
    required CycleTrackerState cycle,
    PostpartumState? postpartumState,
  }) {
    String emoji;
    String text;
    switch (mode) {
      case PreNestMode.periodTracker:
        emoji = '🌸';
        text =
            'Cycle Day ${cycle.currentCycleDay} • ${cycle.currentCyclePhase}';
        break;
      case PreNestMode.planningPregnancy:
        emoji = '🌱';
        text = 'Preconception Baseline • Week 6';
        break;
      case PreNestMode.pregnant:
        emoji = '🍏';
        text = 'Baby is the size of an Apple (~13 cm)';
        break;
      case PreNestMode.postpartum:
        emoji = '👶';
        text = postpartumState != null
            ? postpartumState.babyAgeLabel
            : 'Postpartum Week 3 • Mother & Baby';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: stageColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: stageColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: stageColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineScreenState extends ConsumerState<TimelineScreen> {
  bool _calendarExpanded = false;
  DateTime _displayedCalendarMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
  );
  DateTime? _selectedCalendarDate;

  @override
  Widget build(BuildContext context) {
    final couple = ref.watch(coupleProvider);
    final stage = ref.watch(stageProvider);
    final language = ref.watch(languageProvider);
    final entry = ref.watch(entryProvider);
    final modeState = ref.watch(modeSelectionProvider);
    final cycle = ref.watch(cycleTrackerProvider);
    final checklist = ref.watch(filteredChecklistProvider);
    final completed = ref.watch(completedChecklistProvider);
    final postpartum = ref.watch(postpartumProvider);
    final partner = couple.activePartner;
    final other = couple.otherPartner;
    final otherName = other.name.trim().isEmpty ? 'Partner' : other.name.trim();
    final activeName = partner.name.trim().isEmpty
        ? (partner.role.toLowerCase() == 'him' ? 'Partner' : 'You')
        : partner.name.trim();
    final isPartner =
        partner.id == couple.secondaryPartner.id ||
        partner.role.toLowerCase() == 'him';
    final mode = modeState.activeMode(stage);
    final accent = TimelineScreen._getStageAccentColor(stage);
    final items = checklist.asData?.value ?? const <StageChecklistItem>[];
    final doneCount = items.where((item) => completed.contains(item.id)).length;
    final progress = items.isEmpty ? 0.0 : doneCount / items.length;
    final theme = Theme.of(context);
    final focusedPeriodCalendar =
        _calendarExpanded &&
        modeState.selectedMode == PreNestMode.periodTracker;
    final calendar = _TimelineCalendar(
      accent: accent,
      cycle: modeState.selectedMode == PreNestMode.periodTracker ? cycle : null,
      expanded: _calendarExpanded,
      displayedMonth: _displayedCalendarMonth,
      selectedDate: _selectedCalendarDate,
      onExpandedChanged: (expanded) {
        setState(() => _calendarExpanded = expanded);
      },
      onMonthChanged: (month) {
        setState(() {
          _displayedCalendarMonth = DateTime(month.year, month.month);
          _selectedCalendarDate = null;
        });
      },
      onDateSelected: (date) {
        setState(() => _selectedCalendarDate = date);
      },
      onPeriodStatusChanged: modeState.selectedMode == PreNestMode.periodTracker
          ? (date, isPeriod) => ref
                .read(cycleTrackerProvider.notifier)
                .setPeriodStatus(date, isPeriod: isPeriod)
          : null,
    );

    return PopScope(
      canPop: !focusedPeriodCalendar,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && focusedPeriodCalendar) {
          setState(() => _calendarExpanded = false);
        }
      },
      child: Scaffold(
        backgroundColor: AppTheme.scaffoldBg,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                16,
                16,
                16,
                kBottomNavigationBarHeight + 56,
              ),
              child: focusedPeriodCalendar
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () =>
                                setState(() => _calendarExpanded = false),
                            icon: const Icon(Icons.arrow_back_rounded),
                            label: const Text('Back to timeline'),
                          ),
                        ),
                        calendar,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(mode, language, accent),
                        const SizedBox(height: 14),
                        _sectionHeader(
                          title: 'Daily Journey',
                          subtitle: 'Calendar schedule & milestone status',
                        ),
                        const SizedBox(height: 8),
                        calendar,
                        const SizedBox(height: 12),
                        _TimelineHeroCard(
                          partner: partner,
                          activeName: activeName,
                          otherName: otherName,
                          mode: mode,
                          cycle: cycle,
                          modeState: modeState,
                          entry: entry,
                          postpartum: postpartum,
                          language: language,
                          accent: accent,
                          doneCount: doneCount,
                          totalCount: items.length,
                          progress: progress,
                          theme: theme,
                        ),
                        const SizedBox(height: 16),
                        if (mode != PreNestMode.periodTracker) ...[
                          _sectionHeader(
                            title: 'Stage Checklist',
                            subtitle:
                                'Guided care tasks for your current journey',
                          ),
                          const SizedBox(height: 8),
                          _TimelineChecklistCard(
                            checklist: checklist,
                            completed: completed,
                            doneCount: doneCount,
                            totalCount: items.length,
                            stage: stage,
                            language: language,
                            accent: accent,
                            theme: theme,
                          ),
                        ],
                        const SizedBox(height: 16),
                        _sectionHeader(
                          title: 'Clinical Guidance',
                          subtitle: 'Stage-informed clinical guidance & source attribution',
                        ),
                        const SizedBox(height: 8),
                        const ClinicalStageInsightCard(),
                        if (mode == PreNestMode.periodTracker) ...[
                          const SizedBox(height: 16),
                          _sectionHeader(
                            title: 'Lab Trends & Out-of-Range Flags',
                            subtitle: 'Verified period lab results, trends, and printed-range flags',
                          ),
                          const SizedBox(height: 8),
                          _TimelineLabTrendCard(
                            partner: partner,
                            language: language,
                            accent: accent,
                            theme: theme,
                          ),
                        ],
                        const SizedBox(height: 16),
                        _sectionHeader(
                          title: 'Explore & Tools',
                          subtitle:
                              'Privacy lock & mode-specific health utilities',
                        ),
                        const SizedBox(height: 8),
                        _TimelineExploreSection(language: language),
                        const SizedBox(height: 12),
                        _TimelineMoreTools(
                          title: 'More ${_modeLabel(mode, language)} tools',
                          shortcuts: TimelineScreen._getShortcutsForMode(
                            mode,
                            language,
                          ),
                        ),
                        if (isPartner && mode != PreNestMode.periodTracker) ...[
                          const SizedBox(height: 16),
                          PartnerStoryCards(stage: stage, showHeader: true),
                        ],
                      ],
                    ),
            ),
          ),
        ),
        floatingActionButton: focusedPeriodCalendar
            ? null
            : FloatingActionButton(
                mini: true,
                backgroundColor: AppTheme.primaryTeal,
                foregroundColor: Colors.white,
                tooltip: AppStrings.t('AI Advisor', language),
                onPressed: () => context.push('/advisor'),
                child: const Icon(Icons.support_agent_rounded),
              ),
      ),
    );
  }

  Widget _buildHeader(PreNestMode mode, AppLanguage language, Color accent) {
    return Row(
      children: [
        Expanded(
          child: Text(
            AppStrings.t('Journey', language),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
        ),
        Material(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _showModes(mode, language),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Text(
                '${_modeLabel(mode, language)} ▾',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _modeLabel(PreNestMode mode, AppLanguage language) {
    switch (mode) {
      case PreNestMode.periodTracker:
        return AppStrings.t('Period Tracker', language);
      case PreNestMode.planningPregnancy:
        return AppStrings.t('Planning', language);
      case PreNestMode.pregnant:
        return AppStrings.t('Pregnancy', language);
      case PreNestMode.postpartum:
        return AppStrings.t('Postpartum', language);
    }
  }

  void _showModes(PreNestMode selected, AppLanguage language) {
    final role = ref.read(sessionRoleProvider);
    if (role.isFather) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Synced from Mother\'s profile — she controls the active stage.',
          ),
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    const modes = [
      (PregnancyStage.trying, 'Period Tracker', Icons.water_drop_rounded),
      (PregnancyStage.plan, 'Planning', Icons.spa_rounded),
      (PregnancyStage.pregnancy, 'Pregnancy', Icons.child_care_rounded),
      (PregnancyStage.postpartum, 'Postpartum', Icons.family_restroom_rounded),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Current Journey',
                    style: Theme.of(sheetContext).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                ...modes.map((option) {
                  final stage = option.$1;
                  final accent = TimelineScreen._getStageAccentColor(stage);
                  return ListTile(
                    leading: Icon(
                      option.$3,
                      color: selected == PreNestMode.fromStage(stage)
                          ? accent
                          : AppTheme.textMuted,
                    ),
                    title: Text(AppStrings.t(option.$2, language)),
                    trailing: selected == PreNestMode.fromStage(stage)
                        ? Icon(Icons.check_rounded, color: accent)
                        : null,
                    onTap: () {
                      ref.read(stageProvider.notifier).setStage(stage);
                      ref
                          .read(modeSelectionProvider.notifier)
                          .selectMode(PreNestMode.fromStage(stage));
                      ref
                          .read(entryProvider.notifier)
                          .syncCurrentMotherSnapshot();
                      Navigator.of(sheetContext).pop();
                    },
                  );
                }),
                TextButton(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    context.push('/onboarding/mode');
                  },
                  child: const Text('Change Mode'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _timelineFlatCard({required Widget child}) => Card(
  elevation: 0,
  color: Colors.white,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(20),
    side: const BorderSide(color: AppTheme.borderLight),
  ),
  child: Padding(padding: const EdgeInsets.all(14), child: child),
);

TextStyle? _timelineHeadingStyle(ThemeData theme) =>
    theme.textTheme.titleSmall?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.bold,
      color: AppTheme.textDark,
    );

Widget _sectionHeader({required String title, required String subtitle}) {
  return Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppTheme.textDark,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
        ),
      ],
    ),
  );
}
