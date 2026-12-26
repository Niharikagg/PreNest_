import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../cycle/cycle_tracker_provider.dart';
import '../profile/profile_provider.dart';
import '../stage/stage_provider.dart';
import 'entry_state.dart';
import 'mode_selection_state.dart';
import 'onboarding_mcq_models.dart';
import 'onboarding_persistence.dart';

/// Presentation data for the 2x2 stage grid cards.
class _StageCardInfo {
  final PreNestMode mode;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final Color containerColor;
  final Color borderColor;

  const _StageCardInfo({
    required this.mode,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.containerColor,
    required this.borderColor,
  });
}

/// Collect-first onboarding flow for "For myself":
/// 1. Name and care stage
/// 2. A key date, followed by cycle length for period tracking
/// 3. A partner code, then navigation to /today
class ModeSelectScreen extends ConsumerStatefulWidget {
  const ModeSelectScreen({super.key});

  @override
  ConsumerState<ModeSelectScreen> createState() => _ModeSelectScreenState();
}

class _ModeSelectScreenState extends ConsumerState<ModeSelectScreen> {
  static const _backgroundColor = AppTheme.scaffoldBg;
  static const _wine = AppTheme.textDark;
  static const _dark = AppTheme.primaryTeal;
  static const _deep = AppTheme.warmRose;
  static const _pink = AppTheme.warmRose;
  static const _light = Colors.white;

  int _currentStep = 0;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _cycleLengthController = TextEditingController();
  PreNestMode _selectedMode = PreNestMode.pregnant;
  DateTime? _selectedDate;
  DateTime? _selectedBleedingEndDate;
  int? _averageCycleLength;
  String? _nameError;

  static const List<_StageCardInfo> _stageCards = [
    _StageCardInfo(
      mode: PreNestMode.periodTracker,
      title: 'Period Tracker',
      subtitle: 'Cycle, symptoms & PCOD/PCOS',
      icon: Icons.water_drop_rounded,
      accentColor: AppTheme.primaryTeal,
      containerColor: AppTheme.warmRoseLight,
      borderColor: AppTheme.borderLight,
    ),
    _StageCardInfo(
      mode: PreNestMode.planningPregnancy,
      title: 'Planning for Pregnancy',
      subtitle: 'Preconception health & habits',
      icon: Icons.spa_rounded,
      accentColor: AppTheme.warmRose,
      containerColor: AppTheme.surfaceMuted,
      borderColor: AppTheme.borderLight,
    ),
    _StageCardInfo(
      mode: PreNestMode.pregnant,
      title: 'Pregnant',
      subtitle: 'Week-by-week & ANC care',
      icon: Icons.child_care_rounded,
      accentColor: AppTheme.warmRose,
      containerColor: AppTheme.tintBlush,
      borderColor: AppTheme.borderLight,
    ),
    _StageCardInfo(
      mode: PreNestMode.postpartum,
      title: 'Postpartum',
      subtitle: 'Recovery & newborn milestones',
      icon: Icons.family_restroom_rounded,
      accentColor: AppTheme.primaryTealDark,
      containerColor: AppTheme.tintBlush,
      borderColor: AppTheme.borderLight,
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Default estimated date to 20 weeks ahead for pregnancy, or 2 weeks ago for cycle
    _selectedDate = DateTime.now().add(const Duration(days: 140));
    try {
      final snap = ref.read(onboardingPersistenceProvider).readSnapshot();
      if (snap.displayName.trim().isNotEmpty) {
        _nameController.text = snap.displayName.trim();
      }
      if (snap.selectedMode != null && snap.selectedMode!.isNotEmpty) {
        for (final mode in PreNestMode.values) {
          if (mode.name == snap.selectedMode) {
            _selectedMode = mode;
            break;
          }
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cycleLengthController.dispose();
    super.dispose();
  }

  void _onNameSubmitted() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() {
        _nameError = 'Please enter your name to personalize your care.';
      });
      return;
    }
    try {
      ref.read(coupleProvider.notifier).setDisplayName(name);
      unawaited(ref.read(onboardingPersistenceProvider).setDisplayName(name));
    } catch (_) {}
    setState(() {
      _nameError = null;
      _currentStep = 1;
    });
  }

  void _onStageSelected(PreNestMode mode) {
    final entry = ref.read(entryProvider);
    final couple = ref.read(coupleProvider);
    final isFatherDirect =
        entry.selectedRole.isFather && !couple.isPaired && !entry.isPaired;

    try {
      unawaited(
        ref.read(onboardingPersistenceProvider).setSelectedMode(mode.name),
      );
      unawaited(
        ref
            .read(onboardingPersistenceProvider)
            .setDisplayName(_nameController.text.trim()),
      );
    } catch (_) {}

    if (isFatherDirect) {
      context.push(
        '/onboarding/mcq',
        extra: OnboardingMcqArgs(
          role: UserRole.father,
          mode: mode,
          displayName: _nameController.text.trim(),
        ),
      );
      return;
    }

    try {
      ref.read(modeSelectionProvider.notifier).selectMode(mode);
    } catch (_) {}

    setState(() {
      _selectedMode = mode;
      switch (mode) {
        case PreNestMode.periodTracker:
          _selectedDate = null;
          _selectedBleedingEndDate = null;
          _averageCycleLength = null;
          _cycleLengthController.clear();
          break;
        case PreNestMode.planningPregnancy:
          _selectedDate = DateTime.now().subtract(const Duration(days: 14));
          break;
        case PreNestMode.pregnant:
          _selectedDate = DateTime.now().add(const Duration(days: 140));
          break;
        case PreNestMode.postpartum:
          _selectedDate = DateTime.now().subtract(const Duration(days: 21));
          break;
      }
      _currentStep = 2;
    });
  }

  Future<void> _pickKeyDate() async {
    final now = DateTime.now();
    DateTime firstDate;
    DateTime lastDate;

    switch (_selectedMode) {
      case PreNestMode.periodTracker:
        firstDate = now.subtract(const Duration(days: 365));
        lastDate = now;
        break;
      case PreNestMode.planningPregnancy:
        firstDate = now.subtract(const Duration(days: 90));
        lastDate = now;
        break;
      case PreNestMode.pregnant:
        firstDate = now.subtract(const Duration(days: 280));
        lastDate = now.add(const Duration(days: 280));
        break;
      case PreNestMode.postpartum:
        firstDate = now.subtract(const Duration(days: 365));
        lastDate = now;
        break;
    }

    final initialDate =
        _selectedDate != null &&
            !_selectedDate!.isBefore(firstDate) &&
            !_selectedDate!.isAfter(lastDate)
        ? _selectedDate!
        : now;
    final picked = await _showDatePicker(
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: _getDatePickerHelpText(),
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        if (_selectedBleedingEndDate != null &&
            _selectedBleedingEndDate!.isBefore(picked)) {
          _selectedBleedingEndDate = null;
        }
      });
    }
  }

  Future<void> _pickBleedingEndDate() async {
    final startDate = _selectedDate;
    if (startDate == null) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = DateTime(startDate.year, startDate.month, startDate.day);
    final lastDate = today;
    final existingEndDate = _selectedBleedingEndDate;
    final initialDate =
        existingEndDate != null &&
            !existingEndDate.isBefore(firstDate) &&
            !existingEndDate.isAfter(lastDate)
        ? existingEndDate
        : firstDate;
    final picked = await _showDatePicker(
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Select the last day of full bleeding',
    );

    if (picked != null) {
      setState(() => _selectedBleedingEndDate = picked);
    }
  }

  Future<DateTime?> _showDatePicker({
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    required String helpText,
  }) {
    return showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: helpText,
      builder: (context, child) {
        final theme = Theme.of(context);
        return Theme(
          data: theme.copyWith(
            colorScheme: theme.colorScheme.copyWith(
              primary: _dark,
              onPrimary: Colors.white,
              surface: _light,
              onSurface: _wine,
            ),
            dialogTheme: DialogThemeData(backgroundColor: _light),
          ),
          child: child!,
        );
      },
    );
  }

  String _getDatePickerHelpText() {
    switch (_selectedMode) {
      case PreNestMode.periodTracker:
        return 'Select the first day of full bleeding';
      case PreNestMode.planningPregnancy:
        return 'Select Last Period or Target Date';
      case PreNestMode.pregnant:
        return 'Select Estimated Due Date (EDD)';
      case PreNestMode.postpartum:
        return 'Select Delivery Date';
    }
  }

  String _getKeyDateTitle() {
    switch (_selectedMode) {
      case PreNestMode.periodTracker:
        return 'When did your last period start?';
      case PreNestMode.planningPregnancy:
        return 'When was your last period or target start date?';
      case PreNestMode.pregnant:
        return 'What is your estimated due date (EDD)?';
      case PreNestMode.postpartum:
        return 'When was your baby delivered?';
    }
  }

  String _getKeyDateSubtitle() {
    switch (_selectedMode) {
      case PreNestMode.periodTracker:
        return 'Choose the first and last days of full bleeding. Day 1 is the first day of full bleeding, not spotting.';
      case PreNestMode.planningPregnancy:
        return 'Helps tailor preconception habit milestones, folic acid streaks, and baseline lab tracking.';
      case PreNestMode.pregnant:
        return 'Calculates week-by-week fetal growth, ANC scan windows, and trimester milestones.';
      case PreNestMode.postpartum:
        return 'Guides newborn immunization (UIP) dates, EPDS mood checkups, and maternal healing.';
    }
  }

  void _finishOnboarding({bool skipDate = false}) {
    final name = _nameController.text.trim();
    final effectiveDate = skipDate ? null : _selectedDate;
    if (_selectedMode == PreNestMode.periodTracker &&
        (effectiveDate == null ||
            _selectedBleedingEndDate == null ||
            _averageCycleLength == null)) {
      return;
    }

    // Generate clean 6-character partner code
    final partnerCode = CoupleNotifier.generate6CharPartnerCode();

    // 1. Save Mother profile state (onboarding finishes after the MCQ flow).
    ref
        .read(coupleProvider.notifier)
        .completeOnboardingForSelf(
          name: name.isNotEmpty ? name : 'Her',
          partnerCode: partnerCode,
          keyDate: effectiveDate,
          persistCompleted: false,
        );

    // 2. Set mode and synchronized stage
    ref.read(modeSelectionProvider.notifier).selectMode(_selectedMode);
    ref.read(stageProvider.notifier).setStage(_selectedMode.stage);
    if (_selectedMode == PreNestMode.periodTracker) {
      ref
          .read(cycleTrackerProvider.notifier)
          .setLastPeriodDates(
            startDate: effectiveDate!,
            endDate: _selectedBleedingEndDate!,
          );
      ref
          .read(cycleTrackerProvider.notifier)
          .setAverageCycleLength(_averageCycleLength!);
    }

    if (effectiveDate != null) {
      ref
          .read(modeSelectionProvider.notifier)
          .setMilestoneNote(
            '${_selectedMode.title} • Date: ${_formatDate(effectiveDate)}',
          );
    }

    // 3. Persist invite code & Mother's sync snapshot for Father pairing
    ref
        .read(entryProvider.notifier)
        .generateInviteCode(explicitCode: partnerCode);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Welcome to PreNest, ${name.isNotEmpty ? name : "Her"}! Partner Code: $partnerCode',
        ),
        backgroundColor: _dark,
        duration: const Duration(seconds: 3),
      ),
    );

    // Route to personalized 10-question MCQ flow before completing onboarding.
    context.push(
      '/onboarding/mcq',
      extra: OnboardingMcqArgs(
        role: UserRole.mother,
        mode: _selectedMode,
        displayName: name.isNotEmpty ? name : 'Her',
        keyDate: effectiveDate,
        bleedingEndDate: _selectedBleedingEndDate,
        averageCycleLength: _averageCycleLength,
      ),
    );
  }

  String _formatDate(DateTime d) {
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
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionRoleProvider);
    final entry = ref.watch(entryProvider);
    final couple = ref.watch(coupleProvider);
    final isPairedFather = role.isFather && (couple.isPaired || entry.isPaired);
    if (isPairedFather) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: AppTheme.textDark,
          title: const Text('Active Stage'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline_rounded, size: 40, color: _dark),
                const SizedBox(height: 12),
                const Text(
                  'Synced from Her profile — she controls the active stage.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => context.pop(),
                  child: const Text('Go Back'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppTheme.textDark,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppTheme.textDark,
          onPressed: () {
            if (_currentStep > 0) {
              setState(() => _currentStep--);
            } else {
              context.go('/onboarding');
            }
          },
        ),
        title: Text(
          'Step ${_currentStep + 1} of ${_selectedMode == PreNestMode.periodTracker ? 4 : 3}',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMuted,
          ),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_backgroundColor, AppTheme.warmRoseLight],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -110,
              right: -100,
              width: 300,
              height: 300,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _light.withValues(alpha: 0.14),
                        _light.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -130,
              left: -100,
              width: 340,
              height: 340,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _pink.withValues(alpha: 0.14),
                        _pink.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: _buildCurrentStepContent(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildNameStep();
      case 1:
        return _buildStageGridStep();
      case 2:
        return _buildKeyDateStep();
      case 3:
        return _buildCycleLengthStep();
      default:
        return const SizedBox.shrink();
    }
  }

  // STEP 1: Ask for her Name
  Widget _buildNameStep() {
    return Column(
      key: const ValueKey('step_name'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.primaryTealLight,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: const Icon(Icons.badge_rounded, color: _dark, size: 32),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'What should we call you?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppTheme.textDark,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Your name personalizes your daily health timeline, clinical doctor summary, and care reminders.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: AppTheme.textMuted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 32),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: TextField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: _wine,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Enter your first name',
                hintStyle: TextStyle(
                  color: _dark.withValues(alpha: 0.55),
                  fontWeight: FontWeight.normal,
                ),
                icon: const Icon(Icons.person_outline_rounded, color: _deep),
                errorText: _nameError,
              ),
              onChanged: (value) {
                unawaited(
                  ref.read(onboardingPersistenceProvider).setDisplayName(value),
                );
              },
              onSubmitted: (_) => _onNameSubmitted(),
            ),
          ),
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: _onNameSubmitted,
          style: FilledButton.styleFrom(
            backgroundColor: _dark,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Continue',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded, size: 18),
            ],
          ),
        ),
      ],
    );
  }

  // STEP 2: 2x2 Pastel Stage Grid
  Widget _buildStageGridStep() {
    final herName = _nameController.text.trim();

    return Column(
      key: const ValueKey('step_stage_grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(
          'Hi $herName, select your journey',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppTheme.textDark,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'PreNest tailors its clinical guidance, vitals trackers, and checklists to your active stage.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: AppTheme.textMuted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 28),

        // 2x2 Pastel Stage Grid
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: 0.88,
          ),
          itemCount: _stageCards.length,
          itemBuilder: (context, index) {
            final card = _stageCards[index];
            final isSelected = _selectedMode == card.mode;

            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _onStageSelected(card.mode),
                borderRadius: BorderRadius.circular(22),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.white : card.containerColor,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: isSelected ? card.accentColor : card.borderColor,
                      width: isSelected ? 2.2 : 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isSelected
                            ? card.accentColor.withValues(alpha: 0.14)
                            : _wine.withValues(alpha: 0.05),
                        blurRadius: isSelected ? 12 : 6,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: card.containerColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: card.borderColor,
                                width: 1.2,
                              ),
                            ),
                            child: Icon(
                              card.icon,
                              color: card.accentColor,
                              size: 24,
                            ),
                          ),
                          if (isSelected)
                            Icon(
                              Icons.check_circle_rounded,
                              color: card.accentColor,
                              size: 22,
                            )
                          else
                            Icon(
                              Icons.radio_button_unchecked_rounded,
                              color: _dark.withValues(alpha: 0.25),
                              size: 20,
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            card.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: isSelected ? card.accentColor : _wine,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            card.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isSelected
                                  ? card.accentColor.withValues(alpha: 0.85)
                                  : _dark.withValues(alpha: 0.8),
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => _onStageSelected(_selectedMode),
          style: FilledButton.styleFrom(
            backgroundColor: _dark,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Next with ${_selectedMode.title}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, size: 18),
            ],
          ),
        ),
      ],
    );
  }

  // STEP 3: Key date screen; period tracking continues to cycle length.
  Widget _buildKeyDateStep() {
    final title = _getKeyDateTitle();
    final subtitle = _getKeyDateSubtitle();

    return Column(
      key: const ValueKey('step_key_date'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.primaryTealLight,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              color: _dark,
              size: 32,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppTheme.textDark,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppTheme.textMuted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 32),

        // Interactive Date Display Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppTheme.borderLight, width: 1.5),
          ),
          color: Colors.white,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _pickKeyDate,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: const Icon(
                      Icons.event_available_rounded,
                      color: _deep,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedMode == PreNestMode.periodTracker
                              ? 'Day 1 of last period'
                              : 'Selected Date',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _deep,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _selectedDate != null
                              ? _formatDate(_selectedDate!)
                              : 'Tap to select date',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _wine,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.edit_calendar_rounded,
                    color: _deep,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ),

        if (_selectedMode == PreNestMode.periodTracker) ...[
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: const BorderSide(color: AppTheme.borderLight, width: 1.5),
            ),
            color: Colors.white,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _selectedDate == null ? null : _pickBleedingEndDate,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 20,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: const Icon(
                        Icons.event_available_rounded,
                        color: _deep,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Last day of bleeding',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _deep,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _selectedBleedingEndDate != null
                                ? _formatDate(_selectedBleedingEndDate!)
                                : _selectedDate == null
                                ? 'Choose start date first'
                                : 'Tap to select date',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: _wine,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.edit_calendar_rounded,
                      color: _deep,
                      size: 22,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],

        const SizedBox(height: 32),

        FilledButton(
          onPressed: _selectedMode == PreNestMode.periodTracker
              ? _selectedDate == null || _selectedBleedingEndDate == null
                    ? null
                    : () => setState(() => _currentStep = 3)
              : () => _finishOnboarding(skipDate: false),
          style: FilledButton.styleFrom(
            backgroundColor: _dark,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  _selectedMode == PreNestMode.periodTracker
                      ? 'Next'
                      : 'Complete Setup & Enter PreNest',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              SizedBox(width: 8),
              Icon(
                _selectedMode == PreNestMode.periodTracker
                    ? Icons.arrow_forward_rounded
                    : Icons.check_rounded,
                size: 18,
              ),
            ],
          ),
        ),

        if (_selectedMode != PreNestMode.periodTracker) ...[
          const SizedBox(height: 14),
          TextButton(
            onPressed: () => _finishOnboarding(skipDate: true),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.primaryTealDark,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            child: const Text(
              'Skip for now',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCycleLengthStep() {
    return Column(
      key: const ValueKey('step_cycle_length'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.primaryTealLight,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: const Icon(Icons.autorenew_rounded, color: _dark, size: 32),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'What is your usual cycle length?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppTheme.textDark,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Count from day 1 of one period to day 1 of the next.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            color: AppTheme.textMuted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 32),
        TextField(
          key: const ValueKey('average-cycle-length'),
          controller: _cycleLengthController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Usual cycle length (days)',
            helperText: 'Enter 21 to 60 days',
            prefixIcon: Icon(Icons.autorenew_rounded),
          ),
          onChanged: (value) {
            final days = int.tryParse(value);
            setState(() {
              _averageCycleLength = days != null && days >= 21 && days <= 60
                  ? days
                  : null;
            });
          },
        ),
        const SizedBox(height: 12),
        const Text(
          'Ovulation and luteal timing vary. These estimates are not reliable contraception or a diagnosis.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 32),
        FilledButton(
          onPressed: _averageCycleLength == null
              ? null
              : () => _finishOnboarding(skipDate: false),
          style: FilledButton.styleFrom(
            backgroundColor: _dark,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  'Complete Setup & Enter PreNest',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              SizedBox(width: 8),
              Icon(Icons.check_rounded, size: 18),
            ],
          ),
        ),
      ],
    );
  }
}
