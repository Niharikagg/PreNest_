import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../cycle/cycle_tracker_provider.dart';
import '../profile/profile_provider.dart';
import '../stage/stage_provider.dart';
import 'entry_state.dart';
import 'mode_selection_state.dart';
import 'onboarding_mcq_models.dart';
import 'onboarding_mcq_state.dart';

/// Personalized 10-question MCQ onboarding flow tailored by [UserRole] + [PreNestMode].
/// Uses strictly `Theme.of(context).colorScheme` tokens from `lib/app/theme.dart`.
class OnboardingMcqScreen extends ConsumerStatefulWidget {
  final OnboardingMcqArgs? args;

  const OnboardingMcqScreen({super.key, this.args});

  @override
  ConsumerState<OnboardingMcqScreen> createState() =>
      _OnboardingMcqScreenState();
}

class _OnboardingMcqScreenState extends ConsumerState<OnboardingMcqScreen> {
  late UserRole _role;
  late PreNestMode _mode;
  List<McqQuestion> _questions = const [];
  bool _isLoading = true;
  String? _loadError;
  int _currentIndex = 0;

  /// In-memory selection map keyed by questionId -> optionId so going back
  /// preserves the user's pick cleanly.
  final Map<String, String> _selectedOptionByQuestion = {};

  @override
  void initState() {
    super.initState();
    final entry = ref.read(entryProvider);
    final stage = ref.read(stageProvider);
    final modeState = ref.read(modeSelectionProvider);

    _role = widget.args?.role ?? entry.selectedRole;
    _mode = widget.args?.mode ?? modeState.activeMode(stage);

    _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    try {
      final list = await OnboardingMcqRepository.loadQuestions(
        role: _role,
        mode: _mode,
      );
      if (!mounted) return;
      final savedState = ref.read(onboardingMcqProvider);
      for (final q in list) {
        final existing = savedState.answerFor(
          role: _role,
          mode: _mode,
          dataTag: q.dataTag,
        );
        if (existing != null && existing.optionId.isNotEmpty) {
          _selectedOptionByQuestion[q.id] = existing.optionId;
        }
      }
      setState(() {
        _questions = list;
        _isLoading = false;
        _loadError = list.isEmpty ? 'No questions found for this mode.' : null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not load your personalized questions.';
      });
    }
  }

  McqQuestion? get _currentQuestion {
    if (_questions.isEmpty ||
        _currentIndex < 0 ||
        _currentIndex >= _questions.length) {
      return null;
    }
    return _questions[_currentIndex];
  }

  McqOption? get _selectedOption {
    final q = _currentQuestion;
    if (q == null) return null;
    final selectedId = _selectedOptionByQuestion[q.id];
    if (selectedId == null) return null;
    for (final opt in q.options) {
      if (opt.id == selectedId) return opt;
    }
    return null;
  }

  void _onSelectOption(McqQuestion question, McqOption option) {
    setState(() {
      _selectedOptionByQuestion[question.id] = option.id;
    });
    ref.read(onboardingMcqProvider.notifier).saveAnswer(
          role: _role,
          mode: _mode,
          question: question,
          option: option,
        );
  }

  void _onBack() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go('/onboarding/mode');
    }
  }

  void _onAdvance({required bool skipped}) {
    if (_questions.isEmpty) {
      _finishFlow();
      return;
    }
    if (!skipped && _selectedOption == null) return;

    if (_currentIndex < _questions.length - 1) {
      setState(() => _currentIndex++);
    } else {
      _finishFlow();
    }
  }

  void _finishFlow() {
    ref
        .read(onboardingMcqProvider.notifier)
        .markCompleted(role: _role, mode: _mode);

    final args = widget.args;
    final displayName = (args?.displayName ?? '').trim();

    if (_role.isMother) {
      final partnerCode =
          ref.read(coupleProvider).partnerInviteCode?.trim().isNotEmpty == true
              ? ref.read(coupleProvider).partnerInviteCode!.trim().toUpperCase()
              : CoupleNotifier.generate6CharPartnerCode();

      ref.read(coupleProvider.notifier).completeOnboardingForSelf(
            name: displayName.isNotEmpty ? displayName : 'Mother',
            partnerCode: partnerCode,
            keyDate: args?.keyDate,
          );

      // Re-apply irregular cycle flag derived from Q2 if saved.
      final irregularityAnswer = ref.read(onboardingMcqProvider).answerFor(
            role: UserRole.mother,
            mode: _mode,
            dataTag: 'cycle_regularity',
          );

      ref.read(modeSelectionProvider.notifier).selectMode(_mode);
      ref.read(stageProvider.notifier).setStage(_mode.stage);

      if (irregularityAnswer != null) {
        final v = irregularityAnswer.value;
        final isIrregular = v == 'somewhat_irregular' ||
            v == 'irregular' ||
            v == 'very_irregular' ||
            v == 'unsure';
        ref
            .read(modeSelectionProvider.notifier)
            .setIrregularCycleMode(isIrregular);
      }

      if (_mode == PreNestMode.periodTracker &&
          args?.keyDate != null &&
          args?.bleedingEndDate != null &&
          args?.averageCycleLength != null) {
        ref.read(cycleTrackerProvider.notifier).setLastPeriodDates(
              startDate: args!.keyDate!,
              endDate: args.bleedingEndDate!,
            );
        ref
            .read(cycleTrackerProvider.notifier)
            .setAverageCycleLength(args.averageCycleLength!);
      }

      if (args?.keyDate != null) {
        final d = args!.keyDate!;
        ref.read(modeSelectionProvider.notifier).setMilestoneNote(
              '${_mode.title} • Date: ${d.day}/${d.month}/${d.year}',
            );
      }

      ref
          .read(entryProvider.notifier)
          .generateInviteCode(explicitCode: partnerCode);
    } else {
      // Father direct onboarding (unpaired until he enters a pairing code later).
      final fatherName = displayName.isNotEmpty ? displayName : 'Father';
      ref.read(coupleProvider.notifier).completeOnboardingWithPartnerCode(
            partnerName: fatherName,
            partnerCode: '',
            syncedMotherSnapshot: null,
          );
      // Local mode display for Father's own direct onboarding session.
      ref.read(modeSelectionProvider.notifier).syncModeFromMother(_mode);
    }

    if (!mounted) return;
    context.go('/onboarding/finale');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: cs.surfaceContainerLow,
        body: Center(
          child: CircularProgressIndicator(color: cs.primary),
        ),
      );
    }

    final question = _currentQuestion;
    if (question == null || _loadError != null) {
      return Scaffold(
        backgroundColor: cs.surfaceContainerLow,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _onBack,
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 40,
                  color: cs.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  _loadError ?? 'Unable to display questions.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(shape: const StadiumBorder()),
                  onPressed: _finishFlow,
                  child: const Text('Continue'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final total = _questions.length;
    final progress = (_currentIndex + 1) / total;
    final selectedOption = _selectedOption;
    final isLast = _currentIndex == total - 1;

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                // Top Header Bar: Back | Rounded Progress Bar | Skip
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back),
                        color: cs.onSurface,
                        tooltip: 'Back',
                        onPressed: _onBack,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor: cs.surfaceContainerHighest,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(cs.primary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => _onAdvance(skipped: true),
                        style: TextButton.styleFrom(
                          foregroundColor: cs.onSurfaceVariant,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                ),

                // Question Body + Options + Conditional Comfort Card
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, anim) {
                        return FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.04, 0),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        );
                      },
                      child: Column(
                        key: ValueKey(question.id),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Question Headline
                          Text(
                            question.question,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: cs.onSurface,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Muted 1-line Subtitle
                          Text(
                            question.subtitle,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 28),

                          // 4 Stacked Option Cards
                          for (final option in question.options) ...[
                            _McqOptionCard(
                              label: option.label,
                              isSelected: selectedOption?.id == option.id,
                              onTap: () => _onSelectOption(question, option),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Conditional Comfort / Acceptance Message
                          // Hidden before selection; smoothly expands ONLY once selected.
                          AnimatedSize(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: selectedOption == null
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: AnimatedSwitcher(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      child: _ComfortMessageCard(
                                        key: ValueKey(
                                          '${question.id}_${selectedOption.id}',
                                        ),
                                        message: selectedOption.comfortMessage,
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Bottom Centered Pill CTA
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: Center(
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: selectedOption == null
                            ? null
                            : () => _onAdvance(skipped: false),
                        style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                          backgroundColor: cs.primary,
                          foregroundColor: cs.onPrimary,
                          disabledBackgroundColor: cs.surfaceContainerHighest,
                          disabledForegroundColor:
                              cs.onSurfaceVariant.withValues(alpha: 0.7),
                          textStyle: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: Text(isLast ? 'Finish' : 'Next'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _McqOptionCard extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _McqOptionCard({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            color: isSelected ? cs.primary : cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: isSelected ? cs.onPrimary : cs.onSurface,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? cs.onPrimary : Colors.transparent,
                  border: Border.all(
                    color: isSelected ? cs.onPrimary : cs.outline,
                    width: 1.8,
                  ),
                ),
                child: isSelected
                    ? Icon(
                        Icons.check,
                        size: 16,
                        color: cs.primary,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComfortMessageCard extends StatelessWidget {
  final String message;

  const _ComfortMessageCard({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: cs.primary.withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.favorite_rounded,
              size: 18,
              color: cs.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onPrimaryContainer,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
