import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../advisor/ai_provider.dart';
import '../profile/profile_provider.dart';
import '../security/vault_lock_provider.dart';
import '../stage/stage.dart';
import '../stage/stage_provider.dart';
import 'couple_hints_provider.dart';

/// Data representation for an individual role-badged story card.
class _StoryCardData {
  final String badgeText;
  final Color tileColor;
  final Color badgeBg;
  final Color badgeTextCol;
  final Color accentColor;
  final Color iconBg;
  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;

  const _StoryCardData({
    required this.badgeText,
    required this.tileColor,
    required this.badgeBg,
    required this.badgeTextCol,
    required this.accentColor,
    required this.iconBg,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
  });
}

/// A clean, reusable horizontal story card carousel for the PreNest partner dashboard.
///
/// Renders solid-tint story cards with role badge pills (`You`, `Both`, `Her`)
/// at the top right, dynamically adapting to the active [PregnancyStage].
class PartnerStoryCards extends ConsumerWidget {
  static const _dark = AppTheme.primaryTeal;
  static const _deep = AppTheme.primaryTealDark;
  static const _light = AppTheme.tintLilac;
  static const _border = AppTheme.borderLight;

  final PregnancyStage? stage;
  final bool showHeader;
  final String? headerTitle;
  final EdgeInsetsGeometry padding;

  const PartnerStoryCards({
    super.key,
    this.stage,
    this.showHeader = true,
    this.headerTitle,
    this.padding = EdgeInsets.zero,
  });

  static IconData _getStageIcon(PregnancyStage stage) {
    switch (stage) {
      case PregnancyStage.trying:
        return Icons.water_drop_rounded;
      case PregnancyStage.plan:
        return Icons.spa_rounded;
      case PregnancyStage.pregnancy:
        return Icons.child_care_rounded;
      case PregnancyStage.postpartum:
        return Icons.family_restroom_rounded;
    }
  }

  static String _getStagePhaseTitle(PregnancyStage stage) {
    switch (stage) {
      case PregnancyStage.trying:
        return 'Period & Cycle Tracking';
      case PregnancyStage.plan:
        return 'Preconception Readiness';
      case PregnancyStage.pregnancy:
        return 'Pregnancy Journey';
      case PregnancyStage.postpartum:
        return 'Fourth Trimester (Postnatal Recovery)';
    }
  }

  static String _getStagePhaseDescription(PregnancyStage stage) {
    switch (stage) {
      case PregnancyStage.trying:
        return 'Synced calmly from Her logged cycle dates. Offer comfort, steady hydration, and gentle support.';
      case PregnancyStage.plan:
        return 'Focusing on shared nutrition, sleep, hydration, and baseline health checks ahead of conception.';
      case PregnancyStage.pregnancy:
        return 'Focus on Her hydration, restful sleep, and preparing together for ANC visits and birth readiness.';
      case PregnancyStage.postpartum:
        return 'Healing from delivery while caring for newborn. Sleep blocks, warm meals, and shared soothing shifts help most.';
    }
  }

  static List<Widget> _buildSupportCues(PregnancyStage stage) {
    final List<
      ({IconData icon, Color color, Color bg, String title, String desc})
    >
    cues;

    switch (stage) {
      case PregnancyStage.trying:
        cues = const [
          (
            icon: Icons.coffee_rounded,
            color: AppTheme.warmRose,
            bg: AppTheme.tintBlush,
            title: 'Comfort & Hydration',
            desc: 'Offer a warm caffeine-free herbal tea or soothing warm pack if she feels lower abdominal pressure.',
          ),
          (
            icon: Icons.restaurant_rounded,
            color: AppTheme.primaryTeal,
            bg: AppTheme.tintLilac,
            title: 'Take Initiative on Meals',
            desc: 'Handle evening dinner prep and kitchen cleanup without waiting for her to ask.',
          ),
          (
            icon: Icons.nightlight_round,
            color: AppTheme.primaryTealDark,
            bg: AppTheme.tintSky,
            title: 'Protect Calm Evening Time',
            desc: 'Keep evening plans relaxed and distraction-free so she can unwind and recharge.',
          ),
        ];
        break;

      case PregnancyStage.plan:
        cues = const [
          (
            icon: Icons.fitness_center_rounded,
            color: AppTheme.primaryTeal,
            bg: AppTheme.tintLilac,
            title: 'Consistent Habits for Him',
            desc: 'Stay true to your own sleep, hydration, and nutrition habits—His health is 50% of the fertility journey.',
          ),
          (
            icon: Icons.directions_walk_rounded,
            color: AppTheme.primaryTealDark,
            bg: AppTheme.tintSky,
            title: 'Screen-Free Decompression',
            desc: 'Invite her for a gentle 15–20 minute stroll after dinner to decompress and talk through shared hopes.',
          ),
          (
            icon: Icons.checklist_rounded,
            color: AppTheme.successGreen,
            bg: AppTheme.tintMint,
            title: 'Preconception Question Check',
            desc: 'Review doctor questions and shared preconception checklists together ahead of your next consultation.',
          ),
        ];
        break;

      case PregnancyStage.pregnancy:
        cues = const [
          (
            icon: Icons.spa_rounded,
            color: AppTheme.primaryTealDark,
            bg: AppTheme.tintSky,
            title: 'Physical Relief & Gentle Rest',
            desc: 'Offer a gentle 10-minute foot or lower-back massage to ease postural strain and support circulation.',
          ),
          (
            icon: Icons.local_drink_rounded,
            color: AppTheme.successGreen,
            bg: AppTheme.tintMint,
            title: 'Hydration & Nutrient Refill',
            desc: 'Keep her water bottle filled and offer a protein-rich or iron-nourishing snack without being asked.',
          ),
          (
            icon: Icons.event_available_rounded,
            color: AppTheme.primaryTeal,
            bg: AppTheme.tintLilac,
            title: 'ANC & Clinic Logistics',
            desc: 'Review upcoming ANC milestone dates, hospital transport options, and have the scan folder organized.',
          ),
        ];
        break;

      case PregnancyStage.postpartum:
        cues = const [
          (
            icon: Icons.bedtime_rounded,
            color: AppTheme.warningAmber,
            bg: AppTheme.tintPeach,
            title: 'Night Shift Ownership',
            desc: 'Take the next burping, soothing, or diaper change shift so she gets an unbroken 2–3 hour sleep block.',
          ),
          (
            icon: Icons.set_meal_rounded,
            color: AppTheme.primaryTeal,
            bg: AppTheme.tintLilac,
            title: 'Hydration & Warm Meals',
            desc: 'Bring her tall glasses of water and nourishing warm meals while she nurses or rests in bed.',
          ),
          (
            icon: Icons.shield_outlined,
            color: AppTheme.warmRose,
            bg: AppTheme.tintBlush,
            title: 'Gatekeep Visitor Energy',
            desc: 'Manage family phone calls and visitor boundaries kindly so her postnatal recovery space stays restful.',
          ),
        ];
        break;
    }

    return cues.map((cue) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(AppTheme.radiusTile),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: cue.bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(cue.icon, size: 18, color: cue.color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cue.title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    cue.desc,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textMuted,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  static void _showHerSupportModal({
    required BuildContext context,
    required WidgetRef ref,
    required PregnancyStage stage,
    required String herName,
    required SmartPartnerHint? activeHint,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(modalContext).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: AppTheme.cardBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top drag handle pill
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderLight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Modal content
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.tintBlush,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.favorite_rounded,
                              color: AppTheme.warmRose,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Support $herName Today',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textDark,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.shield_outlined,
                                      size: 13,
                                      color: AppTheme.primaryTeal,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        'Privacy-Safe • General Support Cues Only',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () => Navigator.of(modalContext).pop(),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Privacy-Safe Stage Snapshot Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceMuted,
                          borderRadius: BorderRadius.circular(AppTheme.radiusTile),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _getStageIcon(stage),
                                  size: 16,
                                  color: AppTheme.primaryTeal,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Stage: ${_getStagePhaseTitle(stage)}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _getStagePhaseDescription(stage),
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.textMuted,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Opted-in Smart Hint (if active & non-raw)
                      if (activeHint != null &&
                          activeHint.hintText.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.tintBlush,
                            borderRadius: BorderRadius.circular(AppTheme.radiusTile),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.lightbulb_rounded,
                                size: 18,
                                color: AppTheme.warmRose,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Gentle Care Hint from ${activeHint.fromPartnerName}:',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.warmRoseDark,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      activeHint.hintText,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textDark,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 18),

                      // 2-3 Practical Empathetic Support Cues
                      const Text(
                        '3 Practical Ways to Support Her Today',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ..._buildSupportCues(stage),

                      const SizedBox(height: 16),

                      // Shortcut Button to PreNest AI Advisor
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.primaryTeal,
                            foregroundColor: AppTheme.cardBg,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppTheme.radiusTile),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(modalContext).pop();
                            context.push('/advisor');
                            ref
                                .read(chatProvider.notifier)
                                .sendMessage(
                                  'How can I support my partner today?',
                                );
                          },
                          icon: const Icon(
                            Icons.support_agent_rounded,
                            size: 20,
                          ),
                          label: const Text(
                            'Ask AI Advisor: "How can I support my partner today?"',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static _StoryCardData _buildYouCard(
    BuildContext context,
    PregnancyStage stage,
  ) {
    const tileColor = AppTheme.tintLilac;
    const badgeBg = AppTheme.cardBg;
    const badgeTextCol = AppTheme.primaryTealDark;
    const accentColor = AppTheme.primaryTeal;
    const iconBg = AppTheme.cardBg;

    switch (stage) {
      case PregnancyStage.trying:
        return _StoryCardData(
          badgeText: 'You',
          tileColor: tileColor,
          badgeBg: badgeBg,
          badgeTextCol: badgeTextCol,
          accentColor: accentColor,
          iconBg: iconBg,
          icon: Icons.spa_rounded,
          title: 'Your Support Habit',
          subtitle: 'Quick daily check-in & learning about cycle comfort',
          actionLabel: 'Open Guides',
          onTap: () => context.push('/guides'),
        );
      case PregnancyStage.plan:
        return _StoryCardData(
          badgeText: 'You',
          tileColor: tileColor,
          badgeBg: badgeBg,
          badgeTextCol: badgeTextCol,
          accentColor: accentColor,
          iconBg: iconBg,
          icon: Icons.fitness_center_rounded,
          title: 'For Him: Daily Habits',
          subtitle:
              'Sleep, movement, cutting tobacco/alcohol & male fertility tips',
          actionLabel: 'View Habits',
          onTap: () => context.push('/planning'),
        );
      case PregnancyStage.pregnancy:
        return _StoryCardData(
          badgeText: 'You',
          tileColor: tileColor,
          badgeBg: badgeBg,
          badgeTextCol: badgeTextCol,
          accentColor: accentColor,
          iconBg: iconBg,
          icon: Icons.directions_car_filled_rounded,
          title: 'Your Partner Prep',
          subtitle: 'Transport, blood donor & ANC visit prep checklist',
          actionLabel: 'View Checklist',
          onTap: () => context.push('/birth-plan'),
        );
      case PregnancyStage.postpartum:
        return _StoryCardData(
          badgeText: 'You',
          tileColor: tileColor,
          badgeBg: badgeBg,
          badgeTextCol: badgeTextCol,
          accentColor: accentColor,
          iconBg: iconBg,
          icon: Icons.bedtime_rounded,
          title: 'Your Rest & Shifts',
          subtitle:
              'Taking a night/diaper shift & checking in on your own energy',
          actionLabel: 'Take Check-In',
          onTap: () => context.push('/couple-quizzes'),
        );
    }
  }

  static _StoryCardData _buildBothCard(
    BuildContext context,
    PregnancyStage stage,
  ) {
    const tileColor = AppTheme.tintSky;
    const badgeBg = AppTheme.cardBg;
    const badgeTextCol = AppTheme.primaryTealDark;
    const accentColor = AppTheme.primaryTealDark;
    const iconBg = AppTheme.cardBg;

    switch (stage) {
      case PregnancyStage.trying:
        return _StoryCardData(
          badgeText: 'Both',
          tileColor: tileColor,
          badgeBg: badgeBg,
          badgeTextCol: badgeTextCol,
          accentColor: accentColor,
          iconBg: iconBg,
          icon: Icons.quiz_rounded,
          title: 'Couple Check-In Quiz',
          subtitle: 'Take a 2-tap check-in or myth-buster together',
          actionLabel: 'Start Quiz',
          onTap: () => context.push('/couple-quizzes'),
        );
      case PregnancyStage.plan:
        return _StoryCardData(
          badgeText: 'Both',
          tileColor: tileColor,
          badgeBg: badgeBg,
          badgeTextCol: badgeTextCol,
          accentColor: accentColor,
          iconBg: iconBg,
          icon: Icons.handshake_rounded,
          title: 'Shared Preconception Prep',
          subtitle: 'Review doctor questions & shared checklists together',
          actionLabel: 'Review Prep',
          onTap: () => context.push('/planning'),
        );
      case PregnancyStage.pregnancy:
        return _StoryCardData(
          badgeText: 'Both',
          tileColor: tileColor,
          badgeBg: badgeBg,
          badgeTextCol: badgeTextCol,
          accentColor: accentColor,
          iconBg: iconBg,
          icon: Icons.event_available_rounded,
          title: 'Next ANC & Questions',
          subtitle: 'Review upcoming visit milestones & birth plan together',
          actionLabel: 'ANC Planner',
          onTap: () => context.push('/anc-planner'),
        );
      case PregnancyStage.postpartum:
        return _StoryCardData(
          badgeText: 'Both',
          tileColor: tileColor,
          badgeBg: badgeBg,
          badgeTextCol: badgeTextCol,
          accentColor: accentColor,
          iconBg: iconBg,
          icon: Icons.vaccines_rounded,
          title: 'Newborn Vaccines & Care',
          subtitle: 'Track UIP vaccine dates & postnatal tasks together',
          actionLabel: 'Postpartum Hub',
          onTap: () => context.push('/postpartum'),
        );
    }
  }

  static _StoryCardData _buildHerCard({
    required BuildContext context,
    required WidgetRef ref,
    required PregnancyStage stage,
    required String herName,
    required SmartPartnerHint? activeHint,
  }) {
    const tileColor = AppTheme.tintPeach;
    const badgeBg = AppTheme.cardBg;
    const badgeTextCol = AppTheme.warmRoseDark;
    const accentColor = AppTheme.warmRose;
    const iconBg = AppTheme.cardBg;

    final String title = "$herName's Snapshot";
    final String subtitle;

    if (activeHint != null && activeHint.hintText.isNotEmpty) {
      subtitle = activeHint.hintText;
    } else {
      switch (stage) {
        case PregnancyStage.trying:
          subtitle = 'Synced cycle phase • Calm support & comfort cues';
          break;
        case PregnancyStage.plan:
          subtitle = 'Preconception Baselines: Shared wellness & daily habits';
          break;
        case PregnancyStage.pregnancy:
          subtitle = 'Pregnancy Snapshot: Hydration, rest & shared ANC prep';
          break;
        case PregnancyStage.postpartum:
          subtitle =
              'Fourth Trimester Recovery: Healing, rest blocks & soothing';
          break;
      }
    }

    return _StoryCardData(
      badgeText: 'Her',
      tileColor: tileColor,
      badgeBg: badgeBg,
      badgeTextCol: badgeTextCol,
      accentColor: accentColor,
      iconBg: iconBg,
      icon: Icons.favorite_rounded,
      title: title,
      subtitle: subtitle,
      actionLabel: 'How to Support',
      onTap: () => _showHerSupportModal(
        context: context,
        ref: ref,
        stage: stage,
        herName: herName,
        activeHint: activeHint,
      ),
    );
  }

  Widget _buildCard(_StoryCardData card) {
    return Material(
      color: card.tileColor,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: card.onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Top Row: icon on top-left, role chip (You / Both / Her) on top-right
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: card.iconBg.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(card.icon, size: 16, color: card.accentColor),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: card.badgeBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      card.badgeText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: card.badgeTextCol,
                      ),
                    ),
                  ),
                ],
              ),

              // Middle: Short Title & 2-Line Subtitle
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    card.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textDark,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    card.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textMuted,
                      height: 1.25,
                    ),
                  ),
                ],
              ),

              // Bottom: Action Cue with Right Chevron
              Row(
                children: [
                  Expanded(
                    child: Text(
                      card.actionLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: card.badgeTextCol,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 10,
                    color: card.badgeTextCol,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PregnancyStage activeStage = stage ?? ref.watch(stageProvider);
    final couple = ref.watch(coupleProvider);
    final hintsState = ref.watch(coupleHintsProvider);
    final lockState = ref.watch(privacySyncProvider);

    // Her name from primary partner
    final herName = couple.primaryPartner.name.trim().isEmpty
        ? 'Her'
        : couple.primaryPartner.name.trim();

    // Check privacy-safe smart hint: Opted-in smart hint if active & shared
    final activeHint =
        (lockState.shareQuizPartnerHints ||
            hintsState.activeSmartHint?.fromPartnerId ==
                couple.primaryPartner.id)
        ? hintsState.activeSmartHint
        : null;

    final cards = [
      _buildYouCard(context, activeStage),
      _buildBothCard(context, activeStage),
      _buildHerCard(
        context: context,
        ref: ref,
        stage: activeStage,
        herName: herName,
        activeHint: activeHint,
      ),
    ];

    return _PartnerStoryCarousel(
      cards: cards.map(_buildCard).toList(growable: false),
      showHeader: showHeader,
      headerTitle: headerTitle ?? 'For You, Both & Her',
      padding: padding,
    );
  }
}

class _PartnerStoryCarousel extends StatefulWidget {
  const _PartnerStoryCarousel({
    required this.cards,
    required this.showHeader,
    required this.headerTitle,
    required this.padding,
  });

  final List<Widget> cards;
  final bool showHeader;
  final String headerTitle;
  final EdgeInsetsGeometry padding;

  @override
  State<_PartnerStoryCarousel> createState() => _PartnerStoryCarouselState();
}

class _PartnerStoryCarouselState extends State<_PartnerStoryCarousel> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    if (page < 0 || page >= widget.cards.length) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.5);
    final cardHeight = (130.0 * textScale) + 34.0;

    return Padding(
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showHeader) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: PartnerStoryCards._light,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.people_alt_rounded,
                      size: 15,
                      color: PartnerStoryCards._dark,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.headerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: PartnerStoryCards._dark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            height: cardHeight,
            child: Row(
              children: [
                SizedBox(
                  width: 36,
                  child: IconButton(
                    onPressed: _currentPage > 0
                        ? () => _goToPage(_currentPage - 1)
                        : null,
                    tooltip: 'Previous card',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(width: 36),
                    icon: const Icon(Icons.arrow_back_ios_rounded, size: 16),
                    color: PartnerStoryCards._deep,
                    disabledColor: PartnerStoryCards._border,
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: widget.cards.length,
                    onPageChanged: (page) =>
                        setState(() => _currentPage = page),
                    itemBuilder: (context, index) => widget.cards[index],
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: IconButton(
                    onPressed: _currentPage < widget.cards.length - 1
                        ? () => _goToPage(_currentPage + 1)
                        : null,
                    tooltip: 'Next card',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(width: 36),
                    icon: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                    color: PartnerStoryCards._deep,
                    disabledColor: PartnerStoryCards._border,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
