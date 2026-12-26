import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/theme.dart';
import '../../../core/l10n/app_l10n.dart';
import '../../couple/partner_story_cards.dart';
import '../../cycle/cycle_tracker_provider.dart';
import '../../onboarding/entry_state.dart';
import '../../onboarding/mode_selection_state.dart';
import '../../postpartum/postpartum_provider.dart';
import '../../stage/stage.dart';
import 'home_hydration_tracker_card.dart';
import 'home_period_tracker_card.dart';
import 'home_planning_calendar_card.dart';
import 'home_postpartum_hero_card.dart';
import 'home_pregnancy_growth_card.dart';

/// Persisted completion state for partner-side ("Him") checklists
/// across Planning, Pregnancy, and Postpartum modes.
///
/// Starts completely empty (no pre-completed tasks).
class PartnerTasksNotifier extends Notifier<Set<String>> {
  static const String _prefsKey = 'prenest_partner_completed_tasks_v1';

  @override
  Set<String> build() {
    unawaited(_hydrate());
    return const <String>{};
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_prefsKey);
      if (saved != null && saved.isNotEmpty) {
        state = {...state, ...saved};
      }
    } catch (_) {
      // Keep empty in-memory state when SharedPreferences is unavailable.
    }
  }

  Future<void> _persist(Set<String> next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, next.toList()..sort());
    } catch (_) {
      // Ignore persistence errors in test/offline environments.
    }
  }

  void toggle(String taskId) {
    final next = Set<String>.from(state);
    if (next.contains(taskId)) {
      next.remove(taskId);
    } else {
      next.add(taskId);
    }
    state = next;
    unawaited(_persist(next));
  }
}

final partnerTasksProvider =
    NotifierProvider<PartnerTasksNotifier, Set<String>>(
      PartnerTasksNotifier.new,
    );

/// Clean, mode-aware **Home** dashboard for the partner-side ("Him")
/// synced read-only from Her active mode.
///
/// Strictly uses `Theme.of(context).colorScheme` and **Her / Him / His** labels.
class PartnerHomeDashboard extends ConsumerWidget {
  const PartnerHomeDashboard({
    super.key,
    required this.mode,
    required this.stage,
    required this.language,
    required this.header,
    required this.quickRemindersAndChecklist,
  });

  final PreNestMode mode;
  final PregnancyStage stage;
  final AppLanguage language;
  final Widget header;
  final Widget quickRemindersAndChecklist;

  static const _planningHabits = [
    (
      id: 'him_plan_sleep',
      title: 'Sleep 7–8 hours',
      subtitle: 'Steady rest supports energy and fertility wellness',
      icon: Icons.bedtime_outlined,
    ),
    (
      id: 'him_plan_exercise',
      title: 'Daily movement or walk',
      subtitle: '20–30 minutes of moderate activity',
      icon: Icons.directions_walk_rounded,
    ),
    (
      id: 'him_plan_water',
      title: 'Stay well hydrated',
      subtitle: 'Keep your water intake steady through the day',
      icon: Icons.water_drop_outlined,
    ),
    (
      id: 'him_plan_substances',
      title: 'Avoid tobacco, alcohol & excess caffeine',
      subtitle: 'Supports sperm quality over the 74–90 day cycle',
      icon: Icons.no_drinks_outlined,
    ),
    (
      id: 'him_plan_bp_sugar',
      title: 'Blood sugar & BP check',
      subtitle: 'Schedule a calm baseline checkup with your doctor',
      icon: Icons.monitor_heart_outlined,
    ),
  ];

  static const _pregnancyTasks = [
    (
      id: 'him_preg_anc',
      title: 'ANC visits prepared',
      subtitle: 'Note upcoming visit dates, questions & scan folder',
      icon: Icons.event_note_outlined,
    ),
    (
      id: 'him_preg_transport',
      title: 'Emergency transport ready',
      subtitle: 'Confirm hospital route, driver/cab contact & 108 saved',
      icon: Icons.local_taxi_outlined,
    ),
    (
      id: 'him_preg_donor',
      title: 'Blood donor on standby',
      subtitle: 'Keep a compatible volunteer contact listed in birth plan',
      icon: Icons.bloodtype_outlined,
    ),
    (
      id: 'him_preg_bag',
      title: 'Hospital bag packed',
      subtitle: 'Essentials, ID, lab reports, MCP card & comfort items',
      icon: Icons.work_outline_rounded,
    ),
  ];

  static const _postpartumTasks = [
    (
      id: 'him_post_shift',
      title: 'Take a burping / soothing shift',
      subtitle: 'Protect an unbroken rest block for Her today',
      icon: Icons.nightlight_outlined,
    ),
    (
      id: 'him_post_meals',
      title: 'Warm meals & water for Her',
      subtitle: 'Refill water bottle and handle meal prep proactively',
      icon: Icons.restaurant_outlined,
    ),
    (
      id: 'him_post_visitors',
      title: 'Coordinate visitors & rest space',
      subtitle: 'Keep home calm and unhurried during recovery',
      icon: Icons.shield_outlined,
    ),
    (
      id: 'him_post_checkup',
      title: 'Postnatal & vaccine visit logistics',
      subtitle: 'Organize transport, MCP card & doctor questions',
      icon: Icons.event_available_outlined,
    ),
  ];

  static Color _modeTint(PreNestMode mode) => switch (mode) {
    PreNestMode.periodTracker => AppTheme.tintBlush,
    PreNestMode.planningPregnancy => AppTheme.tintLilac,
    PreNestMode.pregnant => AppTheme.tintPeach,
    PreNestMode.postpartum => AppTheme.tintMint,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cycle = ref.watch(cycleTrackerProvider);
    final modeState = ref.watch(modeSelectionProvider);
    final postpartum = ref.watch(postpartumProvider);
    final completedTasks = ref.watch(partnerTasksProvider);
    final irregularMode =
        modeState.irregularCycleMode || cycle.irregularCycleMode;
    final modeTint = _modeTint(mode);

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
        children: [header, const SizedBox(height: 16), heroContent],
      ),
    );

    Widget bodyBand(List<Widget> children) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacePage),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );

    return switch (mode) {
      PreNestMode.periodTracker => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heroBand(
            _PartnerSupportHeroCard(
              key: const ValueKey('partner-period-hero-card'),
              badgeText: irregularMode
                  ? 'Synced • Irregular Mode'
                  : 'Synced from Her',
              title: cycle.loggedPeriods.isEmpty
                  ? 'Waiting for Her cycle log'
                  : 'Cycle Day ${cycle.currentCycleDay} • ${_shortPhase(cycle.currentCyclePhase)}',
              subtitle: _periodCue(cycle, irregularMode),
              accentColor: AppTheme.floRed,
              footnote: irregularMode
                  ? 'Irregular-Cycle Mode active — no stressful "late" alerts.'
                  : 'Calm daily cue synced read-only from Her profile.',
            ),
          ),
          bodyBand([
            const HomePeriodTrackerCard(isPostpartum: false, isReadOnly: true),
            const SizedBox(height: AppTheme.spaceSection),
            PartnerStoryCards(stage: stage, showHeader: true),
            const SizedBox(height: AppTheme.spaceSection),
            const HomeHydrationTrackerCard(),
            const SizedBox(height: AppTheme.spaceSection),
            quickRemindersAndChecklist,
          ]),
        ],
      ),
      PreNestMode.planningPregnancy => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heroBand(
            _PartnerSupportHeroCard(
              key: const ValueKey('partner-planning-hero-card'),
              badgeText: 'Planning • Synced',
              title: _planningHeroTitle(cycle),
              subtitle: _planningCue(cycle),
              accentColor: AppTheme.primaryTeal,
              footnote: 'Estimated window only — keep routines calm, supportive & pressure-free.',
            ),
          ),
          bodyBand([
            const HomePlanningCalendarCard(isReadOnly: true),
            const SizedBox(height: AppTheme.spaceSection),
            _PartnerChecklistCard(
              cardKey: const ValueKey('partner-preconception-habits-card'),
              title: 'For Him: Preconception Habits',
              subtitle:
                  'Daily sleep, movement, water, lifestyle & baseline checks',
              items: _planningHabits,
              completedIds: completedTasks,
              onToggle: (id) =>
                  ref.read(partnerTasksProvider.notifier).toggle(id),
            ),
            const SizedBox(height: AppTheme.spaceSection),
            const HomeHydrationTrackerCard(),
            const SizedBox(height: AppTheme.spaceSection),
            quickRemindersAndChecklist,
          ]),
        ],
      ),
      PreNestMode.pregnant => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heroBand(const HomePregnancyGrowthCard(isReadOnly: true)),
          bodyBand([
            _PartnerChecklistCard(
              cardKey: const ValueKey('partner-pregnancy-tasks-card'),
              title: 'For Him: Pregnancy Tasks',
              subtitle: 'ANC visits, emergency transport, blood donor & hospital bag',
              items: _pregnancyTasks,
              completedIds: completedTasks,
              onToggle: (id) =>
                  ref.read(partnerTasksProvider.notifier).toggle(id),
            ),
            const SizedBox(height: AppTheme.spaceSection),
            _EmergencyAndBirthPrepCard(language: language),
            const SizedBox(height: AppTheme.spaceSection),
            const HomeHydrationTrackerCard(),
            const SizedBox(height: AppTheme.spaceSection),
            quickRemindersAndChecklist,
          ]),
        ],
      ),
      PreNestMode.postpartum => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heroBand(const HomePostpartumHeroCard(isReadOnly: true)),
          bodyBand([
            _SharedUipVaccineCard(
              postpartum: postpartum,
              onToggleVaccine: (id) {
                ref.read(postpartumProvider.notifier).toggleVaccine(id);
                ref.read(entryProvider.notifier).syncCurrentMotherSnapshot();
              },
            ),
            const SizedBox(height: AppTheme.spaceSection),
            _PartnerChecklistCard(
              cardKey: const ValueKey('partner-postpartum-tasks-card'),
              title: 'Practical Support Tasks',
              subtitle: 'Night shifts, warm meals, visitor calm & checkup transport',
              items: _postpartumTasks,
              completedIds: completedTasks,
              onToggle: (id) =>
                  ref.read(partnerTasksProvider.notifier).toggle(id),
            ),
            const SizedBox(height: AppTheme.spaceSection),
            _PostpartumEmergencyCard(language: language),
            const SizedBox(height: AppTheme.spaceSection),
            const HomeHydrationTrackerCard(),
            const SizedBox(height: AppTheme.spaceSection),
            quickRemindersAndChecklist,
          ]),
        ],
      ),
    };
  }

  static String _shortPhase(String rawPhase) => switch (rawPhase) {
    'Menstrual phase' => 'Menstrual',
    'Follicular phase' => 'Follicular',
    'Around ovulation' => 'Ovulation',
    _ => 'Luteal',
  };

  static String _periodCue(CycleTrackerState cycle, bool irregularMode) {
    if (cycle.loggedPeriods.isEmpty) {
      return 'When Her period dates are logged, calm phase-aware support cues will appear here automatically.';
    }
    if (irregularMode) {
      return 'Cycles vary naturally in Irregular-Cycle Mode. Check in warmly, keep water & comfort handy, and offer a calm evening without pressure.';
    }
    return switch (cycle.currentCyclePhase) {
      'Menstrual phase' => 'Daily cue: Offer a warm drink, cozy rest space, or take care of dinner and chores tonight.',
      'Follicular phase' => 'Daily cue: Energy may feel lighter — a relaxed evening walk or cooking together is a lovely idea.',
      'Around ovulation' => 'Daily cue: Check in warmly on how She feels and keep hydration and meals steady.',
      _ => 'Daily cue: Energy can dip in the luteal phase — offer extra patience, early rest, and nourishing food.',
    };
  }

  static String _planningHeroTitle(CycleTrackerState cycle) {
    if (cycle.loggedPeriods.isEmpty) {
      return 'Fertile Window & Planning Cue';
    }
    return switch (cycle.currentCyclePhase) {
      'Around ovulation' => 'Estimated Fertile Window',
      'Luteal phase' => 'Two-Week Wait • Calm Support',
      'Menstrual phase' => 'New Cycle • Gentle Reset',
      _ => 'Building Up to Fertile Window',
    };
  }

  static String _planningCue(CycleTrackerState cycle) {
    if (cycle.loggedPeriods.isEmpty) {
      return 'Focus on shared sleep, hydration, and balanced meals. Once Her dates are logged, the synced fertile window cue updates here.';
    }
    return switch (cycle.currentCyclePhase) {
      'Around ovulation' => 'Keep the week relaxed, hydrate well, and prioritize unhurried time together.',
      'Luteal phase' => 'During the two-week wait, skip symptom pressure — plan enjoyable dinners, light walks, and steady rest.',
      'Menstrual phase' => 'Offer warmth, patience, and comfort today. A calm reset helps you both stay grounded.',
      _ => 'Stay consistent with your sleep, water, and daily walk while getting ready for the next fertile window.',
    };
  }
}

class _PartnerSupportHeroCard extends StatelessWidget {
  const _PartnerSupportHeroCard({
    super.key,
    required this.badgeText,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.footnote,
  });

  final String badgeText;
  final String title;
  final String subtitle;
  final Color accentColor;
  final String footnote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
              badgeText,
              style: theme.textTheme.labelSmall?.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 30,
              color: AppTheme.textDark,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppTheme.textMuted,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.sync_rounded, size: 13, color: accentColor),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  footnote,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PartnerChecklistCard extends StatelessWidget {
  const _PartnerChecklistCard({
    required this.cardKey,
    required this.title,
    required this.subtitle,
    required this.items,
    required this.completedIds,
    required this.onToggle,
  });

  final Key cardKey;
  final String title;
  final String subtitle;
  final List<({String id, String title, String subtitle, IconData icon})> items;
  final Set<String> completedIds;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final doneCount = items
        .where((item) => completedIds.contains(item.id))
        .length;
    final progress = items.isEmpty ? 0.0 : doneCount / items.length;

    return Container(
      key: cardKey,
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$doneCount/${items.length}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) Divider(height: 1, color: colorScheme.outlineVariant),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: colorScheme.primary,
                value: completedIds.contains(items[i].id),
                onChanged: (_) => onToggle(items[i].id),
                title: Text(
                  items[i].title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: completedIds.contains(items[i].id)
                        ? colorScheme.onSurfaceVariant
                        : colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                    decoration: completedIds.contains(items[i].id)
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                subtitle: Text(
                  items[i].subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                secondary: Icon(
                  items[i].icon,
                  size: 18,
                  color: colorScheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmergencyAndBirthPrepCard extends StatelessWidget {
  const _EmergencyAndBirthPrepCard({required this.language});

  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      key: const ValueKey('partner-pregnancy-emergency-card'),
      decoration: BoxDecoration(
        color: AppTheme.errorRedLight,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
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
                        AppStrings.t(
                          'Emergency (108) & Birth Preparedness',
                          language,
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppTheme.errorRed,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Shared birth plan & urgent danger signs quick access',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/birth-plan'),
                    icon: const Icon(Icons.assignment_outlined, size: 17),
                    label: const Text('Birth Plan'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.errorRed,
                      side: const BorderSide(color: AppTheme.errorRed),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => context.push('/danger-signs'),
                    icon: const Icon(Icons.phone_in_talk_rounded, size: 17),
                    label: const Text('108 Red Flags'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.errorRed,
                      foregroundColor: AppTheme.cardBg,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PostpartumEmergencyCard extends StatelessWidget {
  const _PostpartumEmergencyCard({required this.language});

  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      key: const ValueKey('partner-postpartum-emergency-card'),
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
                width: 42,
                height: 42,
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
                      AppStrings.t(
                        'Emergency (108) & Postpartum Red Flags',
                        language,
                      ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppTheme.errorRed,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Heavy bleeding, fever, headache, chest pain or breathing issues',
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
}

class _SharedUipVaccineCard extends StatelessWidget {
  const _SharedUipVaccineCard({
    required this.postpartum,
    required this.onToggleVaccine,
  });

  final PostpartumState postpartum;
  final ValueChanged<String> onToggleVaccine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = kUipVaccineSchedule.fold<int>(
      0,
      (sum, g) => sum + g.vaccines.length,
    );
    final done = postpartum.vaccineRecords.length;

    return Container(
      key: const ValueKey('partner-uip-vaccine-tracker-card'),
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
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.vaccines_outlined,
                    size: 20,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'India UIP Newborn Vaccine Tracker',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Birth, 6, 10 & 14 weeks • Shared ($done/$total done)',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final group in kUipVaccineSchedule) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 2),
                child: Text(
                  group.ageGroup,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ...group.vaccines.map((vaccine) {
                final isDone = postpartum.vaccineRecords.containsKey(
                  vaccine.id,
                );
                return CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: colorScheme.primary,
                  value: isDone,
                  onChanged: (_) => onToggleVaccine(vaccine.id),
                  title: Text(
                    vaccine.name,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: isDone
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                      decoration: isDone ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  subtitle: Text(
                    vaccine.details,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
