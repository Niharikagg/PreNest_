import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../stage/stage.dart';

/// Represents a non-raw, empathetic smart hint generated when a partner opts in.
@immutable
class SmartPartnerHint {
  final String id;
  final String fromPartnerId;
  final String fromPartnerName;
  final String hintText;
  final DateTime createdAt;
  final bool isAcknowledged;
  final bool isOptedIn;

  const SmartPartnerHint({
    required this.id,
    required this.fromPartnerId,
    required this.fromPartnerName,
    required this.hintText,
    required this.createdAt,
    this.isAcknowledged = false,
    this.isOptedIn = true,
  });

  factory SmartPartnerHint.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['createdAt'] as String?;
    return SmartPartnerHint(
      id:
          json['id'] as String? ??
          'hint_${DateTime.now().millisecondsSinceEpoch}',
      fromPartnerId: json['fromPartnerId'] as String? ?? '',
      fromPartnerName: json['fromPartnerName'] as String? ?? '',
      hintText: json['hintText'] as String? ?? '',
      createdAt:
          (createdRaw != null ? DateTime.tryParse(createdRaw) : null) ??
          DateTime.now(),
      isAcknowledged: json['isAcknowledged'] as bool? ?? false,
      isOptedIn: json['isOptedIn'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'fromPartnerId': fromPartnerId,
    'fromPartnerName': fromPartnerName,
    'hintText': hintText,
    'createdAt': createdAt.toIso8601String(),
    'isAcknowledged': isAcknowledged,
    'isOptedIn': isOptedIn,
  };

  SmartPartnerHint copyWith({
    String? id,
    String? fromPartnerId,
    String? fromPartnerName,
    String? hintText,
    DateTime? createdAt,
    bool? isAcknowledged,
    bool? isOptedIn,
  }) {
    return SmartPartnerHint(
      id: id ?? this.id,
      fromPartnerId: fromPartnerId ?? this.fromPartnerId,
      fromPartnerName: fromPartnerName ?? this.fromPartnerName,
      hintText: hintText ?? this.hintText,
      createdAt: createdAt ?? this.createdAt,
      isAcknowledged: isAcknowledged ?? this.isAcknowledged,
      isOptedIn: isOptedIn ?? this.isOptedIn,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SmartPartnerHint &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          fromPartnerId == other.fromPartnerId &&
          fromPartnerName == other.fromPartnerName &&
          hintText == other.hintText &&
          createdAt == other.createdAt &&
          isAcknowledged == other.isAcknowledged &&
          isOptedIn == other.isOptedIn;

  @override
  int get hashCode =>
      id.hashCode ^
      fromPartnerId.hashCode ^
      fromPartnerName.hashCode ^
      hintText.hashCode ^
      createdAt.hashCode ^
      isAcknowledged.hashCode ^
      isOptedIn.hashCode;
}

/// Actionable checkup or helping reminder shared between partners.
@immutable
class PartnerCheckupReminder {
  final String id;
  final String title;
  final String
  category; // 'Checkup Prep', 'Shared Medicine Check', 'Supportive Check-in'
  final bool isCompleted;
  final PregnancyStage? stage;

  const PartnerCheckupReminder({
    required this.id,
    required this.title,
    required this.category,
    this.isCompleted = false,
    this.stage,
  });

  PartnerCheckupReminder copyWith({
    String? id,
    String? title,
    String? category,
    bool? isCompleted,
    PregnancyStage? stage,
    bool clearStage = false,
  }) {
    return PartnerCheckupReminder(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      isCompleted: isCompleted ?? this.isCompleted,
      stage: clearStage ? null : (stage ?? this.stage),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PartnerCheckupReminder &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          category == other.category &&
          isCompleted == other.isCompleted &&
          stage == other.stage;

  @override
  int get hashCode =>
      id.hashCode ^
      title.hashCode ^
      category.hashCode ^
      isCompleted.hashCode ^
      stage.hashCode;
}

/// Stage-aware couple quiz or myth-buster item.
@immutable
class CoupleQuizQuestion {
  final String id;
  final String question;
  final List<String> options;
  final PregnancyStage stage;
  final bool isMythBuster;
  final int? correctIndex; // null for open check-ins, index for myth-busters
  final String explanation;

  const CoupleQuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.stage,
    this.isMythBuster = false,
    this.correctIndex,
    this.explanation = '',
  });
}

@immutable
class CoupleHintsState {
  final SmartPartnerHint? activeSmartHint;
  final List<PartnerCheckupReminder> checkupReminders;
  final Map<String, int> quizAnswers;
  final Map<String, int> hintQuizAnswers;
  final List<SmartPartnerHint> sentHintsHistory;
  final List<SmartPartnerHint> receivedHints;
  final DateTime? lastDailyQuizCompletedAt;

  const CoupleHintsState({
    this.activeSmartHint,
    this.checkupReminders = const [],
    this.quizAnswers = const {},
    this.hintQuizAnswers = const {},
    this.sentHintsHistory = const [],
    this.receivedHints = const [],
    this.lastDailyQuizCompletedAt,
  });

  bool get isDailyQuizCompletedToday {
    final completed = lastDailyQuizCompletedAt;
    if (completed == null) return false;
    final now = DateTime.now();
    return completed.year == now.year &&
        completed.month == now.month &&
        completed.day == now.day;
  }

  /// Returns deduplicated, opted-in hints sent by the *other* partner,
  /// sorted newest first.
  List<SmartPartnerHint> partnerVisibleHints(String activePartnerId) {
    final byId = <String, SmartPartnerHint>{};
    void addIfVisible(SmartPartnerHint? hint) {
      if (hint == null || !hint.isOptedIn) return;
      if (hint.fromPartnerId == activePartnerId) return;
      final existing = byId[hint.id];
      if (existing == null ||
          (hint.isAcknowledged && !existing.isAcknowledged)) {
        byId[hint.id] = hint;
      }
    }

    addIfVisible(activeSmartHint);
    for (final hint in receivedHints) {
      addIfVisible(hint);
    }
    for (final hint in sentHintsHistory) {
      addIfVisible(hint);
    }

    final list = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// Returns all opted-in hints stored locally (for syncing across partners).
  List<SmartPartnerHint> get allOptedInHints {
    final byId = <String, SmartPartnerHint>{};
    void addIfOptedIn(SmartPartnerHint? hint) {
      if (hint == null || !hint.isOptedIn) return;
      final existing = byId[hint.id];
      if (existing == null ||
          (hint.isAcknowledged && !existing.isAcknowledged)) {
        byId[hint.id] = hint;
      }
    }

    addIfOptedIn(activeSmartHint);
    for (final hint in sentHintsHistory) {
      addIfOptedIn(hint);
    }
    for (final hint in receivedHints) {
      addIfOptedIn(hint);
    }

    final list = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  CoupleHintsState copyWith({
    SmartPartnerHint? activeSmartHint,
    bool clearActiveHint = false,
    List<PartnerCheckupReminder>? checkupReminders,
    Map<String, int>? quizAnswers,
    Map<String, int>? hintQuizAnswers,
    List<SmartPartnerHint>? sentHintsHistory,
    List<SmartPartnerHint>? receivedHints,
    DateTime? lastDailyQuizCompletedAt,
    bool clearLastDailyQuizCompletedAt = false,
  }) {
    return CoupleHintsState(
      activeSmartHint: clearActiveHint
          ? null
          : (activeSmartHint ?? this.activeSmartHint),
      checkupReminders: checkupReminders ?? this.checkupReminders,
      quizAnswers: quizAnswers ?? this.quizAnswers,
      hintQuizAnswers: hintQuizAnswers ?? this.hintQuizAnswers,
      sentHintsHistory: sentHintsHistory ?? this.sentHintsHistory,
      receivedHints: receivedHints ?? this.receivedHints,
      lastDailyQuizCompletedAt: clearLastDailyQuizCompletedAt
          ? null
          : (lastDailyQuizCompletedAt ?? this.lastDailyQuizCompletedAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CoupleHintsState &&
          runtimeType == other.runtimeType &&
          activeSmartHint == other.activeSmartHint &&
          listEquals(checkupReminders, other.checkupReminders) &&
          mapEquals(quizAnswers, other.quizAnswers) &&
          mapEquals(hintQuizAnswers, other.hintQuizAnswers) &&
          listEquals(sentHintsHistory, other.sentHintsHistory) &&
          listEquals(receivedHints, other.receivedHints) &&
          lastDailyQuizCompletedAt == other.lastDailyQuizCompletedAt;

  @override
  int get hashCode =>
      activeSmartHint.hashCode ^
      checkupReminders.hashCode ^
      quizAnswers.hashCode ^
      hintQuizAnswers.hashCode ^
      sentHintsHistory.hashCode ^
      receivedHints.hashCode ^
      lastDailyQuizCompletedAt.hashCode;
}

/// Interactive 10-question Opt-In Couple Hints check-in quiz.
/// Starts completely empty; answers only generate a gentle cue for Him when
/// the user explicitly opts in.
const List<CoupleQuizQuestion> kOptInHintsQuizCatalog = [
  CoupleQuizQuestion(
    id: 'hint_q1',
    question: '1. How is your physical energy feeling today?',
    options: ['Low / exhausted', 'A bit sluggish', 'Steady', 'Energetic'],
    stage: PregnancyStage.trying,
  ),
  CoupleQuizQuestion(
    id: 'hint_q2',
    question: '2. What kind of support would feel nicest right now?',
    options: [
      'Quiet rest & space',
      'Help with meals or chores',
      'A listening ear',
      'A calm walk together',
    ],
    stage: PregnancyStage.trying,
  ),
  CoupleQuizQuestion(
    id: 'hint_q3',
    question: '3. How comfortable is your body (cramps, bloating, aches)?',
    options: [
      'Strong discomfort',
      'Mild nagging discomfort',
      'Mostly fine',
      'Very comfortable',
    ],
    stage: PregnancyStage.trying,
  ),
  CoupleQuizQuestion(
    id: 'hint_q4',
    question: '4. What would help you unwind tonight?',
    options: [
      'Warm herbal tea or hot water bag',
      'Early quiet bedtime',
      'Light movie or music together',
      'Just no extra errands',
    ],
    stage: PregnancyStage.trying,
  ),
  CoupleQuizQuestion(
    id: 'hint_q5',
    question: '5. How are your stress or overwhelm levels today?',
    options: ['Very high', 'Moderate', 'Mild', 'Calm & grounded'],
    stage: PregnancyStage.trying,
  ),
  CoupleQuizQuestion(
    id: 'hint_q6',
    question: '6. How would you prefer check-ins from your partner today?',
    options: [
      'A short warm message',
      'A quiet hug without questions',
      'Help planning the evening',
      'Open conversation later',
    ],
    stage: PregnancyStage.trying,
  ),
  CoupleQuizQuestion(
    id: 'hint_q7',
    question: '7. How did you sleep last night?',
    options: ['Restless / poor', 'Woke up a few times', 'Okay', 'Rested well'],
    stage: PregnancyStage.trying,
  ),
  CoupleQuizQuestion(
    id: 'hint_q8',
    question: '8. Any food or comfort craving today?',
    options: [
      'Warm home-cooked meal',
      'Something light & soothing',
      'A small sweet treat',
      'No preference right now',
    ],
    stage: PregnancyStage.trying,
  ),
  CoupleQuizQuestion(
    id: 'hint_q9',
    question: '9. How social are you feeling this evening?',
    options: [
      'Need quiet time',
      'Just the two of us',
      'Short family call is fine',
      'Happy to catch up',
    ],
    stage: PregnancyStage.trying,
  ),
  CoupleQuizQuestion(
    id: 'hint_q10',
    question: '10. One small gesture that would brighten your day:',
    options: [
      'Taking one chore off my plate',
      'Bringing water or tea',
      'A few words of appreciation',
      'Sitting quietly together',
    ],
    stage: PregnancyStage.trying,
  ),
];

/// Static catalog of stage-matched quiz questions & myth-busters.
const List<CoupleQuizQuestion> kCoupleQuizCatalog = [
  // 1. Period Tracking / PCOS (Complete 10-question quiz)
  CoupleQuizQuestion(
    id: 'quiz_pcos_1',
    question: '1. Myth or Fact: If cycles are irregular with PCOD/PCOS, natural conception is impossible.',
    options: ['Myth (False)', 'Fact (True)'],
    stage: PregnancyStage.trying,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Myth! With lifestyle balance, inositol/metabolic support, and guidance from a gynecologist, many couples conceive naturally or with simple first-line care.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_pcos_2',
    question: '2. How can partners best support during cycle tracking?',
    options: [
      'Encourage regular sleep & join in healthy home-cooked meals',
      'Remind them constantly about cycle days',
      'Leave all tracking strictly to her alone',
      'Avoid talking about fertility altogether',
    ],
    stage: PregnancyStage.trying,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Partners who actively participate in stress reduction, nourishing meals, and gentle daily walks make cycle care much lighter.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_pcos_3',
    question: '3. Myth or Fact: A "normal" menstrual cycle must be strictly 28 days every single month.',
    options: ['Myth (False)', 'Fact (True)'],
    stage: PregnancyStage.trying,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Myth! Healthy adult cycles typically range from 21 to 35 days, and slight variation of a few days between cycles is very common.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_pcos_4',
    question: '4. What is the most helpful thing to note on a period tracker besides start date?',
    options: [
      'Flow intensity, cramps, energy, mood, and cycle length',
      'Only the exact hour bleeding started',
      'Only whether a weekend was free',
      'Nothing else matters',
    ],
    stage: PregnancyStage.trying,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Tracking flow, pain, sleep, and mood helps spot patterns over several months and gives doctors clearer context.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_pcos_5',
    question: '5. Myth or Fact: Period pain that disrupts daily work or sleep should always be ignored as "normal".',
    options: ['Myth (False)', 'Fact (True)'],
    stage: PregnancyStage.trying,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Myth! Severe pain deserves a respectful gynecology checkup to rule out treatable causes like endometriosis, fibroids, or pelvic inflammation.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_pcos_6',
    question: '6. Which daily habit most steadily supports hormonal & insulin balance in irregular cycles?',
    options: [
      'Consistent sleep, balanced protein/fiber meals, and gentle movement',
      'Skipping meals during busy days',
      'Drinking extra caffeine instead of water',
      'Relying only on crash diets',
    ],
    stage: PregnancyStage.trying,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Steady sleep, fiber-rich home meals, hydration, and regular walking support insulin sensitivity and cycle regularity gently.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_pcos_7',
    question:
        '7. Myth or Fact: Irregular cycles only happen because of weight.',
    options: ['Myth (False)', 'Fact (True)'],
    stage: PregnancyStage.trying,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Myth! Thyroid shifts, high stress, sleep disruption, iron/vitamin deficiencies, and lean PCOS can all affect cycles regardless of body weight.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_pcos_8',
    question: '8. Why is tracking cycle symptoms together with privacy controls useful for couples?',
    options: [
      'It shares gentle support cues without exposing raw private health logs',
      'It lets one partner edit all medical entries',
      'It replaces talking to a doctor',
      'It automatically diagnoses conditions',
    ],
    stage: PregnancyStage.trying,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Opt-in hints protect privacy while making it easy for partners to show empathy on low-energy or high-symptom days.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_pcos_9',
    question: '9. When is a good time to mention irregular cycles to a doctor?',
    options: [
      'When cycles are often under 21 days, over 35 days, missed repeatedly, or very heavy',
      'Never unless emergency care is needed',
      'Only after 10 years of tracking',
      'Only when planning to travel',
    ],
    stage: PregnancyStage.trying,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Early check-ins help rule out thyroid, prolactin, anemia, or metabolic concerns smoothly with a clinician.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_pcos_10',
    question: '10. Myth or Fact: Hydration and warm comfort measures can ease mild menstrual cramping alongside medical advice.',
    options: ['Fact (True)', 'Myth (False)'],
    stage: PregnancyStage.trying,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Fact! Warm compresses, steady hydration, rest, and gentle stretching often help ease mild cramps alongside clinician-recommended care.',
  ),

  // 2. Planning (Complete 10-question quiz)
  CoupleQuizQuestion(
    id: 'quiz_plan_1',
    question: '1. Myth or Fact: Only Her health and supplements matter before conception.',
    options: ['Myth (False)', 'Fact (True)'],
    stage: PregnancyStage.plan,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Myth! His sleep, nutrition, stress, blood sugar/BP checks, and lifestyle habits directly affect sperm health over the preceding 74–90 days.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_plan_2',
    question: '2. What is the most accurate approach to identify the fertile conception window?',
    options: [
      'Assuming ovulation strictly happens on cycle day 14 for everyone',
      'Combining cycle tracking, cervical mucus signs, and LH/temperature cues',
      'Relying solely on a random calendar app date',
      'Waiting until a period feels delayed',
    ],
    stage: PregnancyStage.plan,
    isMythBuster: false,
    correctIndex: 1,
    explanation: 'Ovulation day varies across cycles; combining simple body signs with calendar tracking gives a calmer, more accurate window.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_plan_3',
    question: '3. Roughly how long does it take for His healthy lifestyle habits to show up in sperm quality?',
    options: [
      'About 2–3 days',
      'About 2.5–3 months (74–90 days)',
      'About 2 years',
      'Habits have no effect',
    ],
    stage: PregnancyStage.plan,
    isMythBuster: false,
    correctIndex: 1,
    explanation: 'Sperm maturation takes around 74–90 days, so steady sleep, hydration, movement, and avoiding tobacco/alcohol pay off quickly.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_plan_4',
    question: '4. Myth or Fact: Regular smoking, vaping, or heavy alcohol only affects fertility for Her.',
    options: ['Myth (False)', 'Fact (True)'],
    stage: PregnancyStage.plan,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Myth! Tobacco, alcohol, and excess caffeine can lower sperm count, motility, and DNA quality—cutting back helps both of you.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_plan_5',
    question: '5. Which baseline checks are especially helpful for Him during Planning?',
    options: [
      'Blood pressure, fasting blood sugar/HbA1c, and semen analysis if advised',
      'No checkups are ever useful for Him',
      'Only checking weight once a decade',
      'Only emergency hospital visits',
    ],
    stage: PregnancyStage.plan,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Simple blood pressure, blood sugar, carrier/infection screening, and doctor-advised semen analysis build a clear couple baseline.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_plan_6',
    question:
        '6. How can you make the "two-week wait" feel lighter for both of you?',
    options: [
      'Plan calm routines, enjoyable meals, and avoid testing pressure',
      'Ask every hour if there are symptoms',
      'Stop talking to each other until next month',
      'Spend all night reading alarming forums',
    ],
    stage: PregnancyStage.plan,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Keeping plans gentle, staying hydrated, and avoiding symptom hyper-focus helps reduce stress during the wait.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_plan_7',
    question: '7. Myth or Fact: Overheating (frequent hot laptops directly on lap, tight synthetic wear, heavy saunas) can temporarily affect sperm health.',
    options: ['Fact (True)', 'Myth (False)'],
    stage: PregnancyStage.plan,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Fact! Keeping laptops on a desk/pillow and avoiding frequent high heat supports healthier sperm production.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_plan_8',
    question:
        '8. Which daily habit is easiest to build together while planning?',
    options: [
      'A 15–20 minute evening walk and steady water intake',
      'Skipping breakfast to save time',
      'Late-night caffeine',
      'Working without breaks',
    ],
    stage: PregnancyStage.plan,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Shared walks, balanced Indian home-cooked meals, and water goals keep preconception prep positive and sustainable.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_plan_9',
    question: '9. Myth or Fact: Stress-free, supportive communication helps couples stay consistent with clinic visits.',
    options: ['Fact (True)', 'Myth (False)'],
    stage: PregnancyStage.plan,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Fact! Showing up together, preparing questions ahead of time, and sharing checklists cuts down emotional load.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_plan_10',
    question: '10. What is a helpful first step if you have been trying for 12 months (or 6 months if Her age is 35+)?',
    options: [
      'Book a calm preconception checkup together with a doctor',
      'Blame either partner',
      'Try random unverified supplements',
      'Avoid medical advice completely',
    ],
    stage: PregnancyStage.plan,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'An early, blame-free couple consultation helps check straightforward factors for both of you.',
  ),

  // 3. Pregnancy (Complete 10-question quiz)
  CoupleQuizQuestion(
    id: 'quiz_preg_1',
    question: '1. Myth or Fact: During pregnancy, expecting parents must literally "eat for two" by doubling calories.',
    options: ['Myth (False)', 'Fact (True)'],
    stage: PregnancyStage.pregnancy,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Myth! Calorie needs only rise by about 300–350 kcal/day in the 2nd and 3rd trimesters. Nutrient density (protein, iron, calcium) matters more than volume.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_preg_2',
    question: '2. Why do doctors commonly advise left-side resting in mid-to-late pregnancy?',
    options: [
      'It eases pressure on major blood vessels and supports steady blood flow to the placenta',
      'It is only a superstition with no medical reason',
      'It triggers labor immediately',
      'It must be held strictly 24 hours a day',
    ],
    stage: PregnancyStage.pregnancy,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Left-side resting relieves pressure on the inferior vena cava, helping circulation for both Her and the baby.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_preg_3',
    question: '3. Which 4 practical tasks can Him own during Pregnancy to reduce stress?',
    options: [
      'ANC visit prep, emergency transport, blood donor list, and hospital bag',
      'Ignoring clinic dates until the due date',
      'Waiting to pack the bag during labor',
      'Skipping reading danger signs',
    ],
    stage: PregnancyStage.pregnancy,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Owning logistics ahead of time lets Her focus on rest and makes urgent decisions calm and fast.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_preg_4',
    question: '4. Myth or Fact: In India, emergency ambulance number 108 should be saved and ready before the third trimester.',
    options: ['Fact (True)', 'Myth (False)'],
    stage: PregnancyStage.pregnancy,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Fact! Having 108, the hospital address, and a backup driver ready ensures zero delay during urgent red flags.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_preg_5',
    question: '5. Which warning sign warrants immediate medical evaluation or calling 108?',
    options: [
      'Heavy bleeding, severe headache with blurred vision, sudden swelling, or reduced baby movement',
      'Mild craving for fruit',
      'Wanting an extra pillow',
      'Feeling sleepy after a warm meal',
    ],
    stage: PregnancyStage.pregnancy,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Knowing urgent red flags together helps you act swiftly and protect both Her and the baby.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_preg_6',
    question: '6. How can Him help Her absorb iron tablets better (as advised by the doctor)?',
    options: [
      'Offer iron with vitamin C–rich foods and keep a 2-hour gap from calcium/tea/coffee',
      'Mix iron directly into hot tea',
      'Double the dose without asking a doctor',
      'Skip water when taking tablets',
    ],
    stage: PregnancyStage.pregnancy,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Simple timing reminders—separating calcium and iron and keeping water handy—make daily supplements much more effective.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_preg_7',
    question: '7. Myth or Fact: A blood donor standby is part of good Birth Preparedness planning in India.',
    options: ['Fact (True)', 'Myth (False)'],
    stage: PregnancyStage.pregnancy,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Fact! Identifying a compatible volunteer blood donor ahead of delivery is a smart WHO/MoHFW preparedness step.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_preg_8',
    question:
        '8. What is a gentle way for Him to bond with the baby before birth?',
    options: [
      'Talking or reading softly to the bump and attending scans together',
      'Waiting until the baby turns 1 year old',
      'Skipping ANC visits when busy',
      'Never asking questions at checkups',
    ],
    stage: PregnancyStage.pregnancy,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'By mid-pregnancy babies begin responding to familiar voices, making quiet evening moments deeply reassuring.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_preg_9',
    question: '9. Myth or Fact: Mild tiredness or mood shifts in pregnancy mean something is wrong.',
    options: ['Myth (False)', 'Fact (True)'],
    stage: PregnancyStage.pregnancy,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Myth! Hormonal and physical shifts make fatigue common. Steady rest, hydration, and listening without judgment help most.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_preg_10',
    question:
        '10. What should always be carried inside the Hospital & ANC folder?',
    options: [
      'Verified lab reports, ultrasound copies, blood group card, ID, and doctor contact',
      'Only a blank notebook',
      'Old expired prescriptions only',
      'Nothing until after discharge',
    ],
    stage: PregnancyStage.pregnancy,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Keeping a clean folder (and One-Page Doctor Summary PDF) ready saves crucial minutes at every visit.',
  ),

  // 4. Postpartum (Complete 10-question quiz)
  CoupleQuizQuestion(
    id: 'quiz_post_1',
    question: '1. Myth or Fact: Recovery is fully complete by the 6-week routine checkup.',
    options: ['Myth (False)', 'Fact (True)'],
    stage: PregnancyStage.postpartum,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Myth! The 6-week visit is just an early milestone. Physical healing, hormonal rebalancing, and emotional recovery continue for months.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_post_2',
    question: '2. What is the best way for Him to support during the early postpartum weeks?',
    options: [
      'Taking ownership of burping, soothing, diaper shifts, meals, and protecting Her sleep blocks',
      'Waiting to be asked for every single task',
      'Hosting lots of noisy visitors every day',
      'Assuming Her recovery is effortless',
    ],
    stage: PregnancyStage.postpartum,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Proactive shift-sharing and protected sleep blocks are the strongest buffers against postpartum exhaustion.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_post_3',
    question: '3. Which India UIP newborn immunization milestones come in the first 14 weeks?',
    options: [
      'At Birth, 6 Weeks, 10 Weeks, and 14 Weeks',
      'Only at 5 years old',
      'None in the first year',
      'Only if the baby gets a fever',
    ],
    stage: PregnancyStage.postpartum,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'The Universal Immunization Programme (UIP) covers newborn vaccines at Birth, 6, 10, and 14 weeks—tracking them together prevents missed dates.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_post_4',
    question: '4. Myth or Fact: Emotional overwhelm or sadness can affect both Her and Him after birth.',
    options: ['Fact (True)', 'Myth (False)'],
    stage: PregnancyStage.postpartum,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Fact! Sleep deprivation and big transitions affect both parents. Checking in kindly and seeking doctor support early is healthy.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_post_5',
    question: '5. Which postpartum red flag requires urgent medical attention or calling 108?',
    options: [
      'Heavy bleeding soaking pads rapidly, high fever, severe headache, chest pain, or trouble breathing',
      'Baby waking up for a regular feed',
      'Wanting a warm glass of water',
      'Mild tiredness after a long night',
    ],
    stage: PregnancyStage.postpartum,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Recognizing postnatal warning signs promptly protects Her during the recovery window.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_post_6',
    question: '6. How can Him help protect Her calm recovery space at home?',
    options: [
      'Kindly coordinating visitor timings, phone calls, and household errands',
      'Inviting surprise guests during nap times',
      'Leaving chores piled up for later',
      'Discouraging Her from resting',
    ],
    stage: PregnancyStage.postpartum,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Setting warm, polite boundaries with visitors helps Her rest, feed, and heal without pressure.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_post_7',
    question: '7. Myth or Fact: Keeping water and warm nourishing snacks within arm’s reach helps Her recover steadily.',
    options: ['Fact (True)', 'Myth (False)'],
    stage: PregnancyStage.postpartum,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Fact! Hydration and warm protein/iron-rich meals support energy and postnatal healing every single day.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_post_8',
    question:
        '8. What should you bring to every newborn UIP vaccination visit?',
    options: [
      'Immunization card / MCP card, baby’s weight record, and doctor questions',
      'Nothing at all',
      'Only old grocery receipts',
      'Wait until the nurse asks next month',
    ],
    stage: PregnancyStage.postpartum,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Having the MCP/immunization card and notes ready keeps the newborn schedule accurate and stress-free.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_post_9',
    question: '9. Myth or Fact: Men taking an active hands-on role in soothing, bathing, and burping strengthens baby bonding.',
    options: ['Fact (True)', 'Myth (False)'],
    stage: PregnancyStage.postpartum,
    isMythBuster: true,
    correctIndex: 0,
    explanation: 'Fact! Everyday hands-on care builds confidence for Him and deep comfort for the baby.',
  ),
  CoupleQuizQuestion(
    id: 'quiz_post_10',
    question: '10. If Her low mood or anxiety lasts more than 2 weeks, what is the kindest next step?',
    options: [
      'Listen warmly and offer to book/attend a supportive doctor or counselor check-in together',
      'Tell Her to just shake it off',
      'Ignore it completely',
      'Keep it a secret forever',
    ],
    stage: PregnancyStage.postpartum,
    isMythBuster: false,
    correctIndex: 0,
    explanation: 'Persistent low mood is treatable and common—compassionate listening and professional care make a huge difference.',
  ),
];

/// Riverpod Notifier managing couple hints, supportive quizzes, and shared checkups.
class CoupleHintsNotifier extends Notifier<CoupleHintsState> {
  static const String _sentHintsKey = 'prenest_couple_hints_history_v1';
  static const String _receivedHintsKey = 'prenest_couple_hints_received_v1';
  static const String _dailyQuizCompletedAtKey =
      'prenest_daily_quiz_completed_at_v1';

  @override
  CoupleHintsState build() {
    Future.microtask(_hydrateFromStorage);
    return const CoupleHintsState(
      activeSmartHint: null,
      checkupReminders: [],
      quizAnswers: {},
      sentHintsHistory: [],
      receivedHints: [],
    );
  }

  Future<void> _hydrateFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sentRaw = prefs.getString(_sentHintsKey);
      final receivedRaw = prefs.getString(_receivedHintsKey);
      final completedRaw = prefs.getString(_dailyQuizCompletedAtKey);

      final sent = _decodeHintList(sentRaw);
      final received = _decodeHintList(receivedRaw);
      final completedAt = completedRaw != null
          ? DateTime.tryParse(completedRaw)
          : null;

      if (sent.isEmpty && received.isEmpty && completedAt == null) return;

      final mergedSent = _mergeHintLists(state.sentHintsHistory, sent);
      final mergedReceived = _mergeHintLists(state.receivedHints, received);
      final latestActive =
          state.activeSmartHint ??
          (mergedSent.isNotEmpty
              ? mergedSent.first
              : (mergedReceived.isNotEmpty ? mergedReceived.first : null));

      state = state.copyWith(
        activeSmartHint: latestActive,
        sentHintsHistory: mergedSent,
        receivedHints: mergedReceived,
        lastDailyQuizCompletedAt: state.lastDailyQuizCompletedAt ?? completedAt,
      );
    } catch (_) {
      // Keep in-memory empty initial state working in environments without platform channels.
    }
  }

  Future<void> _persistState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _sentHintsKey,
        jsonEncode(state.sentHintsHistory.map((h) => h.toJson()).toList()),
      );
      await prefs.setString(
        _receivedHintsKey,
        jsonEncode(state.receivedHints.map((h) => h.toJson()).toList()),
      );
      final completed = state.lastDailyQuizCompletedAt;
      if (completed != null) {
        await prefs.setString(
          _dailyQuizCompletedAtKey,
          completed.toIso8601String(),
        );
      }
    } catch (_) {
      // Safe fallback when SharedPreferences is unavailable (e.g., widget tests).
    }
  }

  static List<SmartPartnerHint> _decodeHintList(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((e) => SmartPartnerHint.fromJson(Map<String, dynamic>.from(e)))
          .where((h) => h.hintText.trim().isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static List<SmartPartnerHint> _mergeHintLists(
    List<SmartPartnerHint> existing,
    List<SmartPartnerHint> incoming,
  ) {
    final byId = <String, SmartPartnerHint>{};
    for (final h in existing) {
      byId[h.id] = h;
    }
    for (final h in incoming) {
      final prev = byId[h.id];
      if (prev == null) {
        byId[h.id] = h;
      } else if (h.isAcknowledged && !prev.isAcknowledged) {
        byId[h.id] = prev.copyWith(isAcknowledged: true);
      }
    }
    final list = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// Submits the supportive check-in quiz. If optInToSendHint is true,
  /// generates a supportive, non-raw partner hint.
  void submitSupportCheckIn({
    required String fromPartnerId,
    required String fromPartnerName,
    required String selectedOption,
    required bool optInToSendHint,
    required String role, // 'Her' or 'Him'
  }) {
    if (!optInToSendHint) {
      // User opted out: reflections remain private
      return;
    }

    String generatedHint;
    final isHer = role.toLowerCase().contains('her');

    if (selectedOption.contains('Quiet rest')) {
      generatedHint = isHer
          ? "She's leaning toward quiet rest & help with meals—offering to take care of dinner or giving her a calm wind-down tonight could mean a lot."
          : "He's feeling tired and could use quiet rest tonight—a relaxed evening and sharing tomorrow's chores can help him recharge.";
    } else if (selectedOption.contains('Help with meals')) {
      generatedHint = isHer
          ? "She could really use a hand with meals and household chores today—taking charge of a nourishing meal would be a huge relief."
          : "He's managing a lot of logistics today—taking initiative on a meal or running an errand together would lighten the load.";
    } else if (selectedOption.contains('Talking it through')) {
      generatedHint = isHer
          ? "She's hoping for an open, listening ear—setting aside a distraction-free 15 minutes to listen without fixing can create great comfort."
          : "He wants to stay closely involved—taking 15 minutes to share thoughts and talk through upcoming plans will bring great reassurance.";
    } else if (selectedOption.contains('walk together')) {
      generatedHint = isHer
          ? "She'd love some gentle fresh air and quiet companionship—inviting her for a calm 15-minute evening walk could lift both spirits."
          : "He'd love some unwinding time together—a gentle evening walk or relaxing tea together would be wonderful.";
    } else {
      generatedHint = isHer
          ? "She took a supportive check-in today—sharing a warm hug, checking in on hydration, and offering gentle appreciation will brighten her day."
          : "He took a supportive check-in today—expressing appreciation for his involvement and presence makes the journey feel truly shared.";
    }

    final newHint = SmartPartnerHint(
      id: 'hint_${DateTime.now().millisecondsSinceEpoch}',
      fromPartnerId: fromPartnerId,
      fromPartnerName: fromPartnerName,
      hintText: generatedHint,
      createdAt: DateTime.now(),
      isAcknowledged: false,
      isOptedIn: true,
    );

    state = state.copyWith(
      activeSmartHint: newHint,
      sentHintsHistory: _mergeHintLists(state.sentHintsHistory, [newHint]),
      lastDailyQuizCompletedAt: DateTime.now(),
    );
    _persistState();
  }

  /// Records an answer to a quiz or myth-buster question.
  void answerQuizQuestion(String questionId, int optionIndex) {
    state = state.copyWith(
      quizAnswers: {...state.quizAnswers, questionId: optionIndex},
    );
  }

  /// Resets the answers for a specific stage's 10-question quiz so it can be
  /// retaken daily or anytime without ever locking.
  void resetStageQuiz(PregnancyStage stage) {
    final idsToRemove = kCoupleQuizCatalog
        .where((q) => q.stage == stage)
        .map((q) => q.id)
        .toSet();
    final remaining = Map<String, int>.from(state.quizAnswers)
      ..removeWhere((key, _) => idsToRemove.contains(key));
    state = state.copyWith(quizAnswers: remaining);
  }

  /// Records an answer to an opt-in couple hints quiz question.
  void answerHintQuizQuestion(String questionId, int optionIndex) {
    state = state.copyWith(
      hintQuizAnswers: {...state.hintQuizAnswers, questionId: optionIndex},
    );
  }

  /// Clears all opt-in hints quiz draft answers back to empty while preserving
  /// previously sent opted-in hints in history.
  void clearHintQuizAnswers() {
    state = state.copyWith(hintQuizAnswers: const {});
  }

  /// Starts a fresh retake of the Daily Check-In Quiz by resetting today's
  /// draft answers cleanly without deleting previously sent hints.
  void startFreshDailyQuiz() {
    state = state.copyWith(hintQuizAnswers: const {});
  }

  /// Builds an empathetic, non-raw supportive cue preview from draft answers
  /// without exposing raw quiz answers.
  String buildHintPreview({
    required Map<String, int> answers,
    required String role,
  }) {
    final isHer = role.toLowerCase().contains('her');
    final cues = <String>[];
    final energy = answers['hint_q1'];
    final support = answers['hint_q2'];
    final comfort = answers['hint_q3'];
    final stress = answers['hint_q5'];
    final gesture = answers['hint_q10'];

    if (energy == 0 || energy == 1) {
      cues.add(
        isHer ? 'her energy feels low today' : 'his energy feels low today',
      );
    }
    if (comfort == 0 || comfort == 1) {
      cues.add(
        isHer
            ? 'she could use extra physical comfort'
            : 'he could use extra comfort and rest',
      );
    }
    if (stress == 0 || stress == 1) {
      cues.add('keeping the evening calm and light would help');
    }
    if (support != null) {
      final supportOptions = kOptInHintsQuizCatalog[1].options;
      if (support >= 0 && support < supportOptions.length) {
        cues.add('preferred support: ${supportOptions[support].toLowerCase()}');
      }
    }
    if (gesture != null) {
      final gestureOptions = kOptInHintsQuizCatalog[9].options;
      if (gesture >= 0 && gesture < gestureOptions.length) {
        cues.add(
          'small helpful gesture: ${gestureOptions[gesture].toLowerCase()}',
        );
      }
    }

    final prefix = isHer
        ? 'Gentle cue from Her check-in:'
        : 'Gentle cue from His check-in:';
    if (cues.isEmpty) {
      return '$prefix A warm hug, water check-in, and gentle appreciation will mean a lot today.';
    }
    return '$prefix ${cues.join(' • ')}.';
  }

  /// Generates an empathetic, non-raw gentle cue for the partner from the
  /// 10-question opt-in hints quiz answers. Always marks the daily quiz
  /// completed with a fresh timestamp while allowing unlimited retakes.
  SmartPartnerHint? submitHintsQuiz({
    required String fromPartnerId,
    required String fromPartnerName,
    required bool optInToSendHint,
    required String role,
  }) {
    final now = DateTime.now();
    if (!optInToSendHint) {
      state = state.copyWith(lastDailyQuizCompletedAt: now);
      _persistState();
      return null;
    }

    final hintText = buildHintPreview(
      answers: state.hintQuizAnswers,
      role: role,
    );
    final newHint = SmartPartnerHint(
      id: 'hint_${now.millisecondsSinceEpoch}',
      fromPartnerId: fromPartnerId,
      fromPartnerName: fromPartnerName,
      hintText: hintText,
      createdAt: now,
      isAcknowledged: false,
      isOptedIn: true,
    );

    state = state.copyWith(
      activeSmartHint: newHint,
      sentHintsHistory: _mergeHintLists(state.sentHintsHistory, [newHint]),
      lastDailyQuizCompletedAt: now,
    );
    _persistState();
    return newHint;
  }

  /// Merges synced opted-in hints coming from `couple_sync_repository.dart`.
  void mergeSyncedHints(List<SmartPartnerHint> incoming) {
    final optedIn = incoming.where((h) => h.isOptedIn).toList();
    if (optedIn.isEmpty) return;
    final mergedReceived = _mergeHintLists(state.receivedHints, optedIn);
    final latest =
        state.activeSmartHint ??
        (mergedReceived.isNotEmpty ? mergedReceived.first : null);
    state = state.copyWith(
      receivedHints: mergedReceived,
      activeSmartHint: latest,
    );
    _persistState();
  }

  /// Toggles a checkup/helping reminder completion.
  void toggleCheckupReminder(String id) {
    state = state.copyWith(
      checkupReminders: [
        for (final item in state.checkupReminders)
          if (item.id == id)
            item.copyWith(isCompleted: !item.isCompleted)
          else
            item,
      ],
    );
  }

  /// Adds a new partner checkup reminder.
  void addCheckupReminder({
    required String title,
    required String category,
    PregnancyStage? stage,
  }) {
    final newItem = PartnerCheckupReminder(
      id: 'chk_${DateTime.now().millisecondsSinceEpoch}',
      title: title.trim(),
      category: category,
      isCompleted: false,
      stage: stage,
    );
    state = state.copyWith(
      checkupReminders: [...state.checkupReminders, newItem],
    );
  }

  /// Deletes a checkup reminder.
  void deleteCheckupReminder(String id) {
    state = state.copyWith(
      checkupReminders: state.checkupReminders
          .where((item) => item.id != id)
          .toList(),
    );
  }

  /// Clears the active smart hint banner (preserves sent/received history).
  void clearActiveHint() {
    state = state.copyWith(clearActiveHint: true);
  }

  /// Marks a specific partner hint as acknowledged/read across active,
  /// received, and sent collections.
  void acknowledgeHint(String hintId) {
    final updatedActive =
        (state.activeSmartHint != null && state.activeSmartHint!.id == hintId)
        ? state.activeSmartHint!.copyWith(isAcknowledged: true)
        : state.activeSmartHint;
    final updatedSent = [
      for (final h in state.sentHintsHistory)
        if (h.id == hintId) h.copyWith(isAcknowledged: true) else h,
    ];
    final updatedReceived = [
      for (final h in state.receivedHints)
        if (h.id == hintId) h.copyWith(isAcknowledged: true) else h,
    ];
    state = state.copyWith(
      activeSmartHint: updatedActive,
      sentHintsHistory: updatedSent,
      receivedHints: updatedReceived,
    );
    _persistState();
  }

  /// Marks the active smart hint as acknowledged/read.
  void acknowledgeActiveHint() {
    final active = state.activeSmartHint;
    if (active != null) {
      acknowledgeHint(active.id);
    }
  }
}

/// Provider for couple hints, checkup reminders, and stage quizzes.
final coupleHintsProvider =
    NotifierProvider<CoupleHintsNotifier, CoupleHintsState>(() {
      return CoupleHintsNotifier();
    });
