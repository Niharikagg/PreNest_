import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/l10n/tts_service.dart';
import '../profile/profile_provider.dart';
import 'mood_state_insight_provider.dart';

class PartnerSupportInsightCard extends ConsumerStatefulWidget {
  const PartnerSupportInsightCard({super.key});

  @override
  ConsumerState<PartnerSupportInsightCard> createState() =>
      _PartnerSupportInsightCardState();
}

class _PartnerSupportInsightCardState
    extends ConsumerState<PartnerSupportInsightCard> {
  static const Map<String, String> _moodEmojis = {
    'Calm': '😌',
    'Happy': '😊',
    'Tired': '🥱',
    'Anxious': '💭',
    'Low Energy': '🔋',
    'Irritable': '⚡',
  };

  bool _detailsExpanded = false;

  void _readAloudInsight(
    MoodStateInsight insight,
    bool isPartner,
    AppLanguage lang,
  ) {
    final buffer = StringBuffer();

    if (isPartner) {
      buffer.write('Partner summary: ${insight.partnerStateSummary}. ');
      buffer.write(
        'Recommended partner support: ${insight.partnerSupportCue}. ',
      );
      buffer.write('Clinical observation: ${insight.professionalGuidance}. ');
      buffer.write('Source: ${insight.sourceAttribution}.');
    } else {
      buffer.write('Current state summary: ${insight.stateSummary}. ');
      buffer.write('Professional guidance: ${insight.professionalGuidance}. ');
      buffer.write('Source: ${insight.sourceAttribution}. ');
      if (insight.doctorQuestions.isNotEmpty) {
        buffer.write('Suggested questions for your doctor: ');
        for (int i = 0; i < insight.doctorQuestions.length; i++) {
          buffer.write('${i + 1}: ${insight.doctorQuestions[i]} ');
        }
      }
    }

    ref.read(ttsServiceProvider).speak(buffer.toString(), lang);
  }

  @override
  Widget build(BuildContext context) {
    final insight = ref.watch(moodStateInsightProvider);
    final activeMood = ref.watch(activeMoodProvider);
    final currentLang = ref.watch(languageProvider);
    final couple = ref.watch(coupleProvider);
    final activePartner = couple.activePartner;
    final isPartner =
        activePartner.id == couple.secondaryPartner.id ||
        activePartner.role.toLowerCase() == 'him';
    final otherName = couple.otherPartner.name.trim();

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isPartner
                        ? const Color(0xFFFEF3C7)
                        : AppTheme.primaryTealLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isPartner
                        ? Icons.favorite_rounded
                        : Icons.psychology_outlined,
                    color: isPartner
                        ? const Color(0xFFD97706)
                        : AppTheme.primaryTeal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isPartner
                            ? 'Partner Support Insight'
                            : 'Mood & State Insights',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      Text(
                        isPartner
                            ? 'Synthesized for ${otherName.isEmpty ? 'Partner' : otherName} • Private chats protected'
                            : 'Source-linked non-diagnostic guidance',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.volume_up_outlined,
                    size: 20,
                    color: AppTheme.primaryTeal,
                  ),
                  tooltip: 'Read insight aloud',
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      _readAloudInsight(insight, isPartner, currentLang),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isPartner
                    ? const Color(0xFFFFFBEB)
                    : const Color(0xFFFFF5F7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isPartner
                      ? const Color(0xFFFDE68A)
                      : const Color(0xFF99F6E4),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isPartner
                        ? Icons.lightbulb_rounded
                        : Icons.auto_awesome_rounded,
                    size: 16,
                    color: isPartner
                        ? const Color(0xFFD97706)
                        : const Color(0xFFE83E62),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isPartner
                          ? insight.partnerStateSummary
                          : insight.stateSummary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isPartner
                            ? const Color(0xFF92400E)
                            : const Color(0xFFC43255),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () =>
                    setState(() => _detailsExpanded = !_detailsExpanded),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  _detailsExpanded ? 'Hide details' : 'View insight',
                  style: const TextStyle(
                    color: AppTheme.primaryTeal,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: _detailsExpanded
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!isPartner) ...[
                          const Text(
                            'Quick Mood Check-In (Tap to refresh insight)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: Row(
                              children: kAvailableMoodCheckIns.map((mood) {
                                final isSelected = activeMood == mood;
                                final emoji = _moodEmojis[mood] ?? '✨';
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    selected: isSelected,
                                    label: Text('$emoji $mood'),
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? AppTheme.primaryTealDark
                                          : AppTheme.textDark,
                                    ),
                                    selectedColor: AppTheme.primaryTealLight,
                                    backgroundColor: const Color(0xFFFFF8FA),
                                    side: BorderSide(
                                      color: isSelected
                                          ? AppTheme.primaryTeal
                                          : AppTheme.borderLight,
                                    ),
                                    onSelected: (selected) {
                                      if (selected) {
                                        ref
                                            .read(activeMoodProvider.notifier)
                                            .setMood(mood);
                                      }
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (isPartner)
                          _insightDetailBox(
                            title: 'Empathetic Action Suggestion',
                            child: Text(
                              insight.partnerSupportCue,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textDark,
                                height: 1.35,
                              ),
                            ),
                          ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class ClinicalStageInsightCard extends ConsumerStatefulWidget {
  const ClinicalStageInsightCard({super.key});

  @override
  ConsumerState<ClinicalStageInsightCard> createState() =>
      _ClinicalStageInsightCardState();
}

class _ClinicalStageInsightCardState
    extends ConsumerState<ClinicalStageInsightCard> {
  bool _clinicalExpanded = false;

  @override
  Widget build(BuildContext context) {
    final insight = ref.watch(moodStateInsightProvider);

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    color: Color(0xFF15803D),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Clinical Stage Insight',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Non-Diagnostic',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              insight.professionalGuidance,
              maxLines: _clinicalExpanded ? null : 2,
              overflow: _clinicalExpanded
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.textDark,
                height: 1.4,
              ),
            ),
            TextButton(
              onPressed: () =>
                  setState(() => _clinicalExpanded = !_clinicalExpanded),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(_clinicalExpanded ? 'Read less' : 'Read more'),
            ),
            if (_clinicalExpanded) ...[
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.verified_rounded,
                    size: 12,
                    color: AppTheme.primaryTeal,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Source: ${insight.sourceAttribution}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class DoctorVisitQuestionsCard extends ConsumerStatefulWidget {
  const DoctorVisitQuestionsCard({super.key});

  @override
  ConsumerState<DoctorVisitQuestionsCard> createState() =>
      _DoctorVisitQuestionsCardState();
}

class _DoctorVisitQuestionsCardState
    extends ConsumerState<DoctorVisitQuestionsCard> {
  bool _questionsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final questions = ref.watch(moodStateInsightProvider).doctorQuestions;
    final countLabel =
        '${questions.length} ${questions.length == 1 ? 'question' : 'questions'}';

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () =>
                setState(() => _questionsExpanded = !_questionsExpanded),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3E8FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.contact_support_outlined,
                      color: Color(0xFF7C3AED),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Questions for Your Next Doctor Visit',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textDark,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Personalized discussion points for your doctor',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      countLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF7C3AED),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _questionsExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppTheme.textMuted,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: _questionsExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 1, color: AppTheme.borderLight),
                        const SizedBox(height: 10),
                        ...questions.map(
                          (question) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '• ',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF7C3AED),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    question,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.textDark,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

Widget _insightDetailBox({
  required String title,
  required Widget child,
  Widget? trailing,
}) {
  return Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppTheme.borderLight),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.menu_book_rounded,
              size: 14,
              color: AppTheme.primaryTeal,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}
