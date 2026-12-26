import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/l10n/tts_service.dart';
import '../cycle/cycle_tracker_provider.dart';
import '../couple/partner_story_cards.dart';
import '../insights/mood_state_insight_card.dart';
import '../onboarding/entry_state.dart';
import '../onboarding/mode_selection_state.dart';
import '../postpartum/postpartum_provider.dart';
import '../profile/profile_provider.dart';
import '../reminders/medicine_reminders_provider.dart';
import '../stage/checklist_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';
import 'widgets/home_hydration_tracker_card.dart';
import 'widgets/home_period_tracker_card.dart';
import 'widgets/home_planning_calendar_card.dart';
import 'widgets/home_postpartum_hero_card.dart';
import 'widgets/home_pregnancy_growth_card.dart';
import 'widgets/partner_home_dashboard.dart';

part 'widgets/timeline_calendar.dart';
part 'widgets/timeline_hero_card.dart';
part 'widgets/timeline_checklist_card.dart';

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
        return AppTheme.successGreen;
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
            : 'Postpartum • Her & Baby';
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
  final List<({String id, String title, bool done})> _dailyChecklist = [];
  final TextEditingController _checklistInputController =
      TextEditingController();

  @override
  void dispose() {
    _checklistInputController.dispose();
    super.dispose();
  }

  void _addChecklistItem() {
    final title = _checklistInputController.text.trim();
    if (title.isEmpty) return;
    setState(() {
      _dailyChecklist.add((
        id: 'task_${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        done: false,
      ));
      _checklistInputController.clear();
    });
  }

  void _toggleChecklistItem(String id) {
    setState(() {
      final index = _dailyChecklist.indexWhere((item) => item.id == id);
      if (index == -1) return;
      final current = _dailyChecklist[index];
      _dailyChecklist[index] = (
        id: current.id,
        title: current.title,
        done: !current.done,
      );
    });
  }

  void _removeChecklistItem(String id) {
    setState(() {
      _dailyChecklist.removeWhere((item) => item.id == id);
    });
  }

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
    final reminders = ref.watch(medicineRemindersProvider);
    final stageReminders = reminders
        .where((r) => r.stageScope == null || r.stageScope == stage)
        .toList();
    final remindersTaken = stageReminders.where((r) => r.takenToday).length;
    final partner = couple.activePartner;
    final other = couple.otherPartner;
    final otherName = other.name.trim().isEmpty ? 'Partner' : other.name.trim();
    final activeName = partner.name.trim().isEmpty
        ? (partner.role.toLowerCase() == 'him' ? 'Partner' : 'You')
        : partner.name.trim();
    final isPartner =
        partner.id == couple.secondaryPartner.id ||
        partner.role.toLowerCase() == 'him';
    final isFather = ref.watch(sessionRoleProvider).isFather;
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

    final modeTint = switch (mode) {
      PreNestMode.periodTracker => AppTheme.tintBlush,
      PreNestMode.planningPregnancy => AppTheme.tintLilac,
      PreNestMode.pregnant => AppTheme.tintPeach,
      PreNestMode.postpartum => AppTheme.tintMint,
    };

    Widget heroBand(Widget heroContent) => Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [modeTint, AppTheme.scaffoldBg],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.spacePage,
        AppTheme.spacePage,
        AppTheme.spacePage,
        AppTheme.spaceSection,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(mode, language, accent),
          const SizedBox(height: 16),
          heroContent,
        ],
      ),
    );

    Widget bodyBand(List<Widget> children) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacePage),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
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
              padding: const EdgeInsets.only(
                bottom: kBottomNavigationBarHeight + 56,
              ),
              child: isFather
                  ? PartnerHomeDashboard(
                      mode: mode,
                      stage: stage,
                      language: language,
                      header: _buildHeader(mode, language, accent),
                      quickRemindersAndChecklist:
                          _buildPregnancyQuickRemindersAndChecklist(
                            context: context,
                            theme: theme,
                            language: language,
                            stageReminders: stageReminders,
                            remindersTaken: remindersTaken,
                          ),
                    )
                  : focusedPeriodCalendar
                  ? Padding(
                      padding: const EdgeInsets.all(AppTheme.spacePage),
                      child: Column(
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
                      ),
                    )
                  : mode == PreNestMode.pregnant
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heroBand(HomePregnancyGrowthCard(isReadOnly: isFather)),
                        bodyBand([
                          _buildPregnancyToolsSection(
                            context: context,
                            theme: theme,
                            language: language,
                          ),
                          const SizedBox(height: AppTheme.spaceSection),
                          _buildPregnancyEmergencyCard(
                            context: context,
                            theme: theme,
                            language: language,
                          ),
                          const SizedBox(height: AppTheme.spaceSection),
                          const HomeHydrationTrackerCard(),
                          const SizedBox(height: AppTheme.spaceSection),
                          _buildPregnancySymptomCheckerCard(
                            context: context,
                            theme: theme,
                            language: language,
                          ),
                          const SizedBox(height: AppTheme.spaceSection),
                          _buildPregnancyQuickRemindersAndChecklist(
                            context: context,
                            theme: theme,
                            language: language,
                            stageReminders: stageReminders,
                            remindersTaken: remindersTaken,
                          ),
                        ]),
                      ],
                    )
                  : mode == PreNestMode.postpartum
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heroBand(HomePostpartumHeroCard(isReadOnly: isFather)),
                        bodyBand([
                          HomePeriodTrackerCard(
                            isPostpartum: true,
                            isReadOnly: isFather,
                          ),
                          const SizedBox(height: AppTheme.spaceSection),
                          _buildPostpartumToolsSection(
                            context: context,
                            theme: theme,
                            language: language,
                            postpartum: postpartum,
                          ),
                          const SizedBox(height: AppTheme.spaceSection),
                          _buildPregnancyEmergencyCard(
                            context: context,
                            theme: theme,
                            language: language,
                          ),
                          const SizedBox(height: AppTheme.spaceSection),
                          const HomeHydrationTrackerCard(),
                          const SizedBox(height: AppTheme.spaceSection),
                          _buildPostpartumSymptomCheckerCard(
                            context: context,
                            theme: theme,
                            language: language,
                          ),
                          const SizedBox(height: AppTheme.spaceSection),
                          _buildPregnancyQuickRemindersAndChecklist(
                            context: context,
                            theme: theme,
                            language: language,
                            stageReminders: stageReminders,
                            remindersTaken: remindersTaken,
                          ),
                        ]),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heroBand(
                          mode == PreNestMode.periodTracker
                              ? HomePeriodTrackerCard(
                                  isPostpartum: false,
                                  isReadOnly: isFather,
                                )
                              : _buildPlanningCenteredHero(
                                  theme: theme,
                                  cycle: cycle,
                                  modeState: modeState,
                                  postpartum: postpartum,
                                ),
                        ),
                        bodyBand([
                          _buildQuickActionsRow(
                            context: context,
                            theme: theme,
                            language: language,
                            remindersTaken: remindersTaken,
                            remindersTotal: stageReminders.length,
                          ),
                          if (mode == PreNestMode.planningPregnancy) ...[
                            const SizedBox(height: AppTheme.spaceSection),
                            HomePlanningCalendarCard(isReadOnly: isFather),
                          ],
                          const SizedBox(height: AppTheme.spaceSection),
                          const HomeHydrationTrackerCard(),
                          const SizedBox(height: AppTheme.spaceSection),
                          _sectionHeader(
                            title: 'Daily Journey',
                            subtitle: 'Calendar schedule & milestone status',
                          ),
                          const SizedBox(height: 10),
                          calendar,
                          const SizedBox(height: AppTheme.spaceSection),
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
                          if (mode != PreNestMode.periodTracker) ...[
                            const SizedBox(height: AppTheme.spaceSection),
                            _sectionHeader(
                              title: 'Stage Checklist',
                              subtitle:
                                  'Guided care tasks for your current journey',
                            ),
                            const SizedBox(height: 10),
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
                          const SizedBox(height: AppTheme.spaceSection),
                          _sectionHeader(
                            title: 'Clinical Guidance',
                            subtitle: 'Stage-informed clinical guidance & source attribution',
                          ),
                          const SizedBox(height: 10),
                          const ClinicalStageInsightCard(),
                          if (isPartner &&
                              mode != PreNestMode.periodTracker) ...[
                            const SizedBox(height: AppTheme.spaceSection),
                            PartnerStoryCards(stage: stage, showHeader: true),
                          ],
                        ]),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlanningCenteredHero({
    required ThemeData theme,
    required CycleTrackerState cycle,
    required ModeSelectionState modeState,
    required PostpartumState postpartum,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.cardBg.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Preconception Baseline • Week 6',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryTeal,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            TimelineScreen._getGestationalMilestoneTitle(
              PreNestMode.planningPregnancy,
              cycle,
              postpartum,
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            TimelineScreen._getGestationalMilestoneSubtitle(
              PreNestMode.planningPregnancy,
              modeState,
              cycle,
              postpartum,
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppTheme.textMuted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPregnancyEmergencyCard({
    required BuildContext context,
    required ThemeData theme,
    required AppLanguage language,
  }) {
    return Material(
      key: const ValueKey('pregnancy-emergency-108-card'),
      color: AppTheme.errorRedLight,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        onTap: () => context.push('/danger-signs'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppTheme.errorRed,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppTheme.cardBg,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.t('Emergency (108) & Danger Signs', language),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppTheme.errorRed,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Check critical symptoms • One-tap Call 108 on red flags',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.textDark,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.errorRed,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPregnancyToolsSection({
    required BuildContext context,
    required ThemeData theme,
    required AppLanguage language,
  }) {
    final tools = [
      (
        title: AppStrings.t('ANC Visit Planner', language),
        icon: Icons.event_note_rounded,
        route: '/anc-planner',
        isPrimary: true,
      ),
      (
        title: AppStrings.t('Kick Counter', language),
        icon: Icons.touch_app_rounded,
        route: '/kick-counter',
        isPrimary: false,
      ),
      (
        title: AppStrings.t('Contraction Timer', language),
        icon: Icons.timer_outlined,
        route: '/contraction-timer',
        isPrimary: false,
      ),
      (
        title: AppStrings.t('Birth Preparedness Plan', language),
        icon: Icons.assignment_turned_in_rounded,
        route: '/birth-plan',
        isPrimary: false,
      ),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: tools
          .map(
            (tool) => Expanded(
              child: _buildCircularQuickAction(
                context: context,
                theme: theme,
                label: tool.title,
                icon: tool.icon,
                isPrimary: tool.isPrimary,
                onTap: () => context.push(tool.route),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildCircularQuickAction({
    required BuildContext context,
    required ThemeData theme,
    required String label,
    String? subtitle,
    required IconData icon,
    required bool isPrimary,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isPrimary ? AppTheme.primaryTeal : AppTheme.cardBg,
              boxShadow: AppTheme.softShadow,
            ),
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: Icon(
                  icon,
                  size: 24,
                  color: isPrimary ? AppTheme.cardBg : AppTheme.primaryTeal,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppTheme.textDark,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppTheme.textMuted,
                fontSize: 10.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPostpartumToolsSection({
    required BuildContext context,
    required ThemeData theme,
    required AppLanguage language,
    required PostpartumState postpartum,
  }) {
    final colorScheme = theme.colorScheme;
    final totalVaccines = kUipVaccineSchedule.fold<int>(
      0,
      (sum, group) => sum + group.vaccines.length,
    );
    final completedVaccines = postpartum.vaccineRecords.length;
    final completedRecovery = postpartum.completedRecoveryTips.length;
    final answeredEpds = postpartum.epdsAnswers.length;

    final tools = [
      (
        key: const ValueKey('postpartum-uip-vaccine-card'),
        title: AppStrings.t('India UIP Newborn Vaccines', language),
        subtitle: completedVaccines == 0
            ? 'Birth, 6, 10 & 14 wks • 0/$totalVaccines done'
            : 'Birth, 6, 10 & 14 wks • $completedVaccines/$totalVaccines done',
        icon: Icons.vaccines_outlined,
        route: '/postpartum',
      ),
      (
        key: const ValueKey('postpartum-recovery-checkups-card'),
        title: AppStrings.t('Recovery & Postnatal Checkups', language),
        subtitle: completedRecovery == 0
            ? 'Blank until logged'
            : '$completedRecovery recovery checks logged',
        icon: Icons.healing_outlined,
        route: '/postpartum',
      ),
      (
        key: const ValueKey('postpartum-feeding-mood-epds-card'),
        title: AppStrings.t('Feeding / Mood Check-in (EPDS)', language),
        subtitle: answeredEpds == 0
            ? 'No pre-filled answers • 0/10'
            : '$answeredEpds/10 answered • Score ${postpartum.totalEpdsScore}/30',
        icon: Icons.favorite_outline,
        route: '/postpartum',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'Core Postpartum & Newborn Tools',
            style: theme.textTheme.titleSmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        for (var i = 0; i < tools.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Container(
            key: tools[i].key,
            decoration: BoxDecoration(
              color: AppTheme.cardBg,
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              boxShadow: AppTheme.softShadow,
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              leading: Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: AppTheme.tintMint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  tools[i].icon,
                  size: 20,
                  color: AppTheme.successGreen,
                ),
              ),
              title: Text(
                tools[i].title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                tools[i].subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => context.push(tools[i].route),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPostpartumSymptomCheckerCard({
    required BuildContext context,
    required ThemeData theme,
    required AppLanguage language,
  }) {
    final colorScheme = theme.colorScheme;
    return Container(
      key: const ValueKey('postpartum-symptom-checker-card'),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        boxShadow: AppTheme.softShadow,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(
            color: AppTheme.tintMint,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.health_and_safety_outlined,
            color: AppTheme.successGreen,
          ),
        ),
        title: Text(
          AppStrings.t('Symptom Checker', language),
          style: theme.textTheme.titleSmall?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          'Recovery discomforts, comfort tips & red-flag guidance',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: colorScheme.onSurfaceVariant,
        ),
        onTap: () => context.push('/symptom-checker'),
      ),
    );
  }

  Widget _buildPregnancySymptomCheckerCard({
    required BuildContext context,
    required ThemeData theme,
    required AppLanguage language,
  }) {
    final colorScheme = theme.colorScheme;
    return Container(
      key: const ValueKey('pregnancy-symptom-checker-card'),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        boxShadow: AppTheme.softShadow,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(
            color: AppTheme.tintPeach,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.health_and_safety_outlined,
            color: AppTheme.warmRose,
          ),
        ),
        title: Text(
          AppStrings.t('Symptom Checker', language),
          style: theme.textTheme.titleSmall?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          'Trimester discomforts, comfort tips & red-flag guidance',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: colorScheme.onSurfaceVariant,
        ),
        onTap: () => context.push('/symptom-checker'),
      ),
    );
  }

  Widget _buildPregnancyQuickRemindersAndChecklist({
    required BuildContext context,
    required ThemeData theme,
    required AppLanguage language,
    required List<MedicineReminder> stageReminders,
    required int remindersTaken,
  }) {
    final colorScheme = theme.colorScheme;
    final checklistDone = _dailyChecklist.where((item) => item.done).length;

    return Container(
      key: const ValueKey('pregnancy-reminders-checklist-card'),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        boxShadow: AppTheme.softShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.medication_outlined,
                  size: 20,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Quick Reminders',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/reminders'),
                  child: Text(
                    stageReminders.isEmpty
                        ? 'Open Hub'
                        : '$remindersTaken/${stageReminders.length} done',
                  ),
                ),
              ],
            ),
            if (stageReminders.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'No reminders yet. Add medicines, checkups, or vaccines in Reminders or Together.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              ...stageReminders
                  .take(3)
                  .map(
                    (r) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: IconButton(
                        icon: Icon(
                          r.takenToday
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: r.takenToday
                              ? colorScheme.primary
                              : colorScheme.outline,
                        ),
                        onPressed: () {
                          ref
                              .read(medicineRemindersProvider.notifier)
                              .toggleTaken(r.id);
                          ref
                              .read(entryProvider.notifier)
                              .syncCurrentMotherSnapshot();
                        },
                      ),
                      title: Text(
                        r.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface,
                          decoration: r.takenToday
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: Text(
                        'For ${r.forPartner} • ${r.displayScheduleLabel}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
            Divider(height: 20, color: colorScheme.outlineVariant),
            Row(
              children: [
                Icon(
                  Icons.checklist_rounded,
                  size: 20,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Daily Checklist',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (_dailyChecklist.isNotEmpty)
                  Text(
                    '$checklistDone/${_dailyChecklist.length}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _checklistInputController,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addChecklistItem(),
                    decoration: InputDecoration(
                      hintText: 'Add a daily task…',
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _addChecklistItem,
                  child: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_dailyChecklist.isEmpty)
              Text(
                'Your daily checklist is empty until you add tasks.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              ..._dailyChecklist.map(
                (item) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Checkbox(
                    value: item.done,
                    onChanged: (_) => _toggleChecklistItem(item.id),
                  ),
                  title: Text(
                    item.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface,
                      decoration: item.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove task',
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    onPressed: () => _removeChecklistItem(item.id),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionsRow({
    required BuildContext context,
    required ThemeData theme,
    required AppLanguage language,
    required int remindersTaken,
    required int remindersTotal,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: _buildCircularQuickAction(
            context: context,
            theme: theme,
            label: 'Reminders',
            subtitle: '$remindersTaken/$remindersTotal done today',
            icon: Icons.medication_outlined,
            isPrimary: true,
            onTap: () => context.push('/reminders'),
          ),
        ),
        Expanded(
          child: _buildCircularQuickAction(
            context: context,
            theme: theme,
            label: AppStrings.t('Symptom Checker', language),
            subtitle: 'Triage & comfort',
            icon: Icons.health_and_safety_outlined,
            isPrimary: false,
            onTap: () => context.push('/symptom-checker'),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(PreNestMode mode, AppLanguage language, Color accent) {
    final isFather = ref.watch(sessionRoleProvider).isFather;
    return Row(
      children: [
        Expanded(
          child: Text(
            AppStrings.t('Journey', language),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: AppTheme.textMuted,
            ),
          ),
        ),
        Material(
          color: AppTheme.primaryTealLight,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _showModes(mode, language),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              child: Text(
                isFather
                    ? '${_modeLabel(mode, language)} • Synced'
                    : '${_modeLabel(mode, language)} ▾',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryTealDark,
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
            'Synced from Her profile — she controls the active stage.',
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

Widget _timelineFlatCard({required Widget child}) => Container(
  decoration: BoxDecoration(
    color: AppTheme.cardBg,
    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
    boxShadow: AppTheme.softShadow,
  ),
  child: Padding(padding: const EdgeInsets.all(16), child: child),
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
