import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/l10n/tts_service.dart';
import '../couple/couple_hints_provider.dart';
import '../couple/partner_story_cards.dart';
import '../insights/mood_state_insight_card.dart';
import '../onboarding/entry_state.dart';
import '../onboarding/mode_selection_state.dart';
import '../postpartum/postpartum_provider.dart';
import '../profile/profile_provider.dart';
import '../reminders/medicine_reminders_provider.dart';
import '../security/vault_lock_provider.dart';
import '../stage/checklist_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';

part 'widgets/timeline_calendar.dart';
part 'widgets/timeline_hero_card.dart';
part 'widgets/timeline_checklist_card.dart';
part 'widgets/timeline_medicine_card.dart';
part 'widgets/timeline_quizzes_card.dart';
part 'widgets/timeline_explore_section.dart';
part 'widgets/timeline_more_tools.dart';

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
        return const Color(0xFF6D1D32);
      case PregnancyStage.trying:
        return const Color(0xFFB23C59);
      case PregnancyStage.pregnancy:
        return const Color(0xFF8E2B44);
      case PregnancyStage.postpartum:
        return const Color(0xFF4B0F1E);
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
            title: AppStrings.t('Cycle & PCOS Hub', lang),
            subtitle: 'Irregular mode & symptoms',
            icon: Icons.water_drop_rounded,
            accentColor: const Color(0xFFE11D48),
            containerColor: const Color(0xFFFFE4E6),
            route: '/cycle',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Symptom Checker', lang),
            subtitle: 'Discomforts & red flags',
            icon: Icons.health_and_safety_rounded,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/symptom-checker',
          ),
          ModeShortcutItem(
            title: AppStrings.t('PCOS Self-Check', lang),
            subtitle: 'Rule-based check',
            icon: Icons.checklist_rtl_rounded,
            accentColor: const Color(0xFFE11D48),
            containerColor: const Color(0xFFFFE4E6),
            route: '/pcos-self-check',
          ),
          ModeShortcutItem(
            title: AppStrings.t('PCOS Lab Panel', lang),
            subtitle: '10 clinical markers',
            icon: Icons.biotech_rounded,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/pcos-lab-panel',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Vitals Log', lang),
            subtitle: 'Flow, BBT & vitals',
            icon: Icons.monitor_heart,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/vitals',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Trends', lang),
            subtitle: 'Cycle & hormone trends',
            icon: Icons.insights_rounded,
            accentColor: const Color(0xFF0284C7),
            containerColor: const Color(0xFFE0F2FE),
            route: '/trends',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Doctor Summary', lang),
            subtitle: 'One-page PDF & talking points',
            icon: Icons.picture_as_pdf_rounded,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/doctor-summary',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Danger Signs', lang),
            subtitle: AppStrings.t('Critical triage & 108 dispatch', lang),
            icon: Icons.warning_amber_rounded,
            accentColor: const Color(0xFFDC2626),
            containerColor: const Color(0xFFFEE2E2),
            route: '/danger-signs',
          ),
        ];

      case PreNestMode.planningPregnancy:
        return [
          ModeShortcutItem(
            title: AppStrings.t('Planning Hub', lang),
            subtitle: 'Readiness, habits & tests',
            icon: Icons.spa_rounded,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/planning',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Symptom Checker', lang),
            subtitle: 'Preconception comfort & signs',
            icon: Icons.health_and_safety_rounded,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/symptom-checker',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Vitals Log', lang),
            subtitle: 'Preconception health',
            icon: Icons.monitor_heart,
            accentColor: const Color(0xFFE11D48),
            containerColor: const Color(0xFFFFE4E6),
            route: '/vitals',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Records', lang),
            subtitle: 'Preconception labs & tests',
            icon: Icons.folder_shared_rounded,
            accentColor: const Color(0xFF0284C7),
            containerColor: const Color(0xFFE0F2FE),
            route: '/records',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Doctor Summary', lang),
            subtitle: 'One-page PDF & talking points',
            icon: Icons.picture_as_pdf_rounded,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/doctor-summary',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Danger Signs', lang),
            subtitle: AppStrings.t('Critical triage & 108 dispatch', lang),
            icon: Icons.warning_amber_rounded,
            accentColor: const Color(0xFFDC2626),
            containerColor: const Color(0xFFFEE2E2),
            route: '/danger-signs',
          ),
        ];

      case PreNestMode.pregnant:
        return [
          ModeShortcutItem(
            title: AppStrings.t('ANC Planner', lang),
            subtitle: '4+ visits & IFA/calcium',
            icon: Icons.event_note_rounded,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/anc-planner',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Symptom Checker', lang),
            subtitle: 'Trimester comfort & red flags',
            icon: Icons.health_and_safety_rounded,
            accentColor: const Color(0xFF0284C7),
            containerColor: const Color(0xFFE0F2FE),
            route: '/symptom-checker',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Contraction Timer', lang),
            subtitle: '5-1-1 labor tracking',
            icon: Icons.timer_outlined,
            accentColor: const Color(0xFFE11D48),
            containerColor: const Color(0xFFFFE4E6),
            route: '/contraction-timer',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Kick Counter', lang),
            subtitle: '10 kicks in 2h timer',
            icon: Icons.touch_app_rounded,
            accentColor: const Color(0xFF0284C7),
            containerColor: const Color(0xFFE0F2FE),
            route: '/kick-counter',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Birth Plan', lang),
            subtitle: 'Facility, bag & JSY/PMMVY',
            icon: Icons.assignment_turned_in_rounded,
            accentColor: const Color(0xFF7C3AED),
            containerColor: const Color(0xFFF3E8FF),
            route: '/birth-plan',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Doctor Summary', lang),
            subtitle: 'One-page PDF & talking points',
            icon: Icons.picture_as_pdf_rounded,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/doctor-summary',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Danger Signs', lang),
            subtitle: AppStrings.t('Critical triage & 108 dispatch', lang),
            icon: Icons.warning_amber_rounded,
            accentColor: const Color(0xFFDC2626),
            containerColor: const Color(0xFFFEE2E2),
            route: '/danger-signs',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Vitals Log', lang),
            subtitle: AppStrings.t('Track BP & weight metrics', lang),
            icon: Icons.monitor_heart,
            accentColor: const Color(0xFF0D9488),
            containerColor: const Color(0xFFCCFBF1),
            route: '/vitals',
          ),
        ];

      case PreNestMode.postpartum:
        return [
          ModeShortcutItem(
            title: AppStrings.t('Postpartum Care', lang),
            subtitle: 'EPDS, Recovery & UIP',
            icon: Icons.favorite_rounded,
            accentColor: const Color(0xFFD97706),
            containerColor: const Color(0xFFFEF3C7),
            route: '/postpartum',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Symptom Checker', lang),
            subtitle: 'Recovery discomforts & red flags',
            icon: Icons.health_and_safety_rounded,
            accentColor: const Color(0xFFD97706),
            containerColor: const Color(0xFFFEF3C7),
            route: '/symptom-checker',
          ),
          const ModeShortcutItem(
            title: 'Articles & Guides',
            subtitle: 'Evidence-based library',
            icon: Icons.menu_book_rounded,
            accentColor: Color(0xFF0F766E),
            containerColor: Color(0xFFCCFBF1),
            route: '/guides',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Doctor Summary', lang),
            subtitle: 'One-page PDF & talking points',
            icon: Icons.picture_as_pdf_rounded,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/doctor-summary',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Danger Signs', lang),
            subtitle: 'Postnatal red-flag signs',
            icon: Icons.warning_amber_rounded,
            accentColor: const Color(0xFFDC2626),
            containerColor: const Color(0xFFFEE2E2),
            route: '/danger-signs',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Vitals Log', lang),
            subtitle: 'Maternal recovery vitals',
            icon: Icons.monitor_heart,
            accentColor: const Color(0xFF0F766E),
            containerColor: const Color(0xFFCCFBF1),
            route: '/vitals',
          ),
          ModeShortcutItem(
            title: AppStrings.t('Records', lang),
            subtitle: 'Newborn UIP vaccines & card',
            icon: Icons.vaccines_rounded,
            accentColor: const Color(0xFF0284C7),
            containerColor: const Color(0xFFE0F2FE),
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
    PostpartumState postpartumState,
  ) {
    switch (mode) {
      case PreNestMode.periodTracker:
        return 'Cycle Day 12';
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
    PostpartumState postpartumState,
  ) {
    switch (mode) {
      case PreNestMode.periodTracker:
        return modeState.irregularCycleMode
            ? 'Cycle Day 12 • Irregular Mode On'
            : 'Cycle Day 12 • Follicular Phase (~16 days left)';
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
    Color stageColor, [
    PostpartumState? postpartumState,
  ]) {
    String emoji;
    String text;
    switch (mode) {
      case PreNestMode.periodTracker:
        emoji = '🌸';
        text = 'Cycle Day 12 • Follicular Window';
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
  static const _gap = SizedBox(height: 16);

  @override
  Widget build(BuildContext context) {
    final couple = ref.watch(coupleProvider);
    final stage = ref.watch(stageProvider);
    final language = ref.watch(languageProvider);
    final entry = ref.watch(entryProvider);
    final modeState = ref.watch(modeSelectionProvider);
    final lock = ref.watch(privacySyncProvider);
    final checklist = ref.watch(filteredChecklistProvider);
    final completed = ref.watch(completedChecklistProvider);
    final reminders = ref.watch(medicineRemindersProvider);
    final hints = ref.watch(coupleHintsProvider);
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
    final visibleReminders = reminders.where((reminder) {
      if (!lock.shareMedicineReminders &&
          reminder.partnerOwnerId != partner.id &&
          reminder.partnerOwnerId != 'all') {
        return false;
      }
      return (reminder.isSharedWithPartner ||
              reminder.partnerOwnerId == 'all' ||
              reminder.partnerOwnerId == partner.id) &&
          (reminder.stageScope == null || reminder.stageScope == stage);
    }).toList();
    final takenCount = visibleReminders
        .where((reminder) => reminder.takenToday)
        .length;
    final activeHint =
        (lock.shareQuizPartnerHints ||
            hints.activeSmartHint?.fromPartnerId == partner.id)
        ? hints.activeSmartHint
        : null;
    final pendingCheckups = hints.checkupReminders
        .where(
          (checkup) =>
              !checkup.isCompleted &&
              (checkup.stage == null || checkup.stage == stage),
        )
        .length;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFFFF9FA),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(stage, language, accent),
                _gap,
                _TimelineCalendar(accent: accent),
                _gap,
                _TimelineHeroCard(
                  partner: partner,
                  activeName: activeName,
                  otherName: otherName,
                  mode: mode,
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
                _gap,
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
                _gap,
                _TimelineMedicineCard(
                  activeName: activeName,
                  otherName: otherName,
                  language: language,
                  takenCount: takenCount,
                  totalCount: visibleReminders.length,
                ),
                _gap,
                const PartnerSupportInsightCard(),
                _gap,
                const ClinicalStageInsightCard(),
                _gap,
                const DoctorVisitQuestionsCard(),
                _gap,
                _TimelineQuizzesCard(
                  language: language,
                  partnerName: otherName,
                  activePartnerId: partner.id,
                  pendingCount: pendingCheckups,
                  activeHint: activeHint,
                ),
                _gap,
                Text('Explore', style: _timelineHeadingStyle(theme)),
                const SizedBox(height: 12),
                _TimelineExploreSection(language: language),
                const SizedBox(height: 12),
                _TimelineMoreTools(
                  title: 'More ${_modeLabel(stage, language)} tools',
                  shortcuts: TimelineScreen._getShortcutsForMode(
                    mode,
                    language,
                  ),
                ),
                if (isPartner) ...[
                  _gap,
                  PartnerStoryCards(stage: stage, showHeader: true),
                ],
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        mini: true,
        backgroundColor: AppTheme.primaryTeal,
        foregroundColor: Colors.white,
        tooltip: AppStrings.t('AI Advisor', language),
        onPressed: () => context.push('/advisor'),
        child: const Icon(Icons.support_agent_rounded),
      ),
    );
  }

  Widget _buildHeader(
    PregnancyStage stage,
    AppLanguage language,
    Color accent,
  ) {
    return Row(
      children: [
        Expanded(
          child: Text(
            AppStrings.t('Timeline', language),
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
            onTap: () => _showModes(stage, language),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Text(
                '${_modeLabel(stage, language)} ▾',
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

  String _modeLabel(PregnancyStage stage, AppLanguage language) {
    switch (stage) {
      case PregnancyStage.trying:
        return AppStrings.t('Trying', language);
      case PregnancyStage.plan:
        return AppStrings.t('Planning', language);
      case PregnancyStage.pregnancy:
        return AppStrings.t('Pregnancy', language);
      case PregnancyStage.postpartum:
        return AppStrings.t('Postpartum', language);
    }
  }

  void _showModes(PregnancyStage selected, AppLanguage language) {
    const modes = [
      (PregnancyStage.trying, 'Trying', Icons.water_drop_rounded),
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
                      color: selected == stage ? accent : AppTheme.textMuted,
                    ),
                    title: Text(AppStrings.t(option.$2, language)),
                    trailing: selected == stage
                        ? Icon(Icons.check_rounded, color: accent)
                        : null,
                    onTap: () {
                      ref.read(stageProvider.notifier).setStage(stage);
                      ref
                          .read(modeSelectionProvider.notifier)
                          .selectMode(PreNestMode.fromStage(stage));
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
    borderRadius: BorderRadius.circular(16),
    side: const BorderSide(color: AppTheme.borderLight),
  ),
  child: Padding(padding: const EdgeInsets.all(12), child: child),
);

TextStyle? _timelineHeadingStyle(ThemeData theme) =>
    theme.textTheme.titleSmall?.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.bold,
      color: AppTheme.textDark,
    );

class _SourceChip extends StatelessWidget {
  const _SourceChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xFFDCFCE7),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 9.5,
        fontWeight: FontWeight.bold,
        color: Color(0xFF15803D),
      ),
    ),
  );
}
