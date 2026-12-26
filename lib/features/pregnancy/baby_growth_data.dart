/// Static week-by-week fetal growth reference (Weeks 4–40).
///
/// Informational only — actual fetal size varies by pregnancy. Always rely on
/// clinician ultrasound measurements for medical guidance.
class BabyGrowthInfo {
  const BabyGrowthInfo({
    required this.week,
    required this.sizeComparison,
    required this.lengthCm,
    required this.weightGrams,
    required this.milestoneSummary,
    required this.emoji,
  });

  final int week;
  final String sizeComparison;
  final String lengthCm;
  final String weightGrams;
  final String milestoneSummary;
  final String emoji;
}

const Map<int, BabyGrowthInfo> kBabyGrowthByWeek = {
  4: BabyGrowthInfo(
    week: 4,
    sizeComparison: 'About the size of a poppy seed',
    lengthCm: '~0.1 cm',
    weightGrams: '<1 g',
    milestoneSummary: 'Early implantation completes and the tiny blastocyst begins forming the foundations for baby and placenta.',
    emoji: '🌱',
  ),
  5: BabyGrowthInfo(
    week: 5,
    sizeComparison: 'About the size of a sesame seed',
    lengthCm: '~0.2 cm',
    weightGrams: '<1 g',
    milestoneSummary: 'The neural tube starts closing and early cells begin organizing into the heart and circulatory system.',
    emoji: '✨',
  ),
  6: BabyGrowthInfo(
    week: 6,
    sizeComparison: 'About the size of a lentil',
    lengthCm: '~0.5 cm',
    weightGrams: '<1 g',
    milestoneSummary: 'Tiny buds for arms and legs appear, and a rhythmic flutter can often begin developing in the early heart.',
    emoji: '🫘',
  ),
  7: BabyGrowthInfo(
    week: 7,
    sizeComparison: 'About the size of a blueberry',
    lengthCm: '~1.0 cm',
    weightGrams: '<1 g',
    milestoneSummary: 'Facial features like eyes and nostrils start taking shape while brain cells multiply rapidly.',
    emoji: '🫐',
  ),
  8: BabyGrowthInfo(
    week: 8,
    sizeComparison: 'About the size of a raspberry',
    lengthCm: '~1.6 cm',
    weightGrams: '~1 g',
    milestoneSummary: 'Tiny fingers and toes begin forming as webbed paddles, and major organs continue developing.',
    emoji: '🍇',
  ),
  9: BabyGrowthInfo(
    week: 9,
    sizeComparison: 'About the size of a grape',
    lengthCm: '~2.3 cm',
    weightGrams: '~2 g',
    milestoneSummary: 'The embryonic tail disappears and early muscles allow gentle spontaneous movements.',
    emoji: '🍇',
  ),
  10: BabyGrowthInfo(
    week: 10,
    sizeComparison: 'About the size of a strawberry',
    lengthCm: '~3.1 cm',
    weightGrams: '~4 g',
    milestoneSummary: 'Vital organs are now in place and entering a steady phase of growth and maturation.',
    emoji: '🍓',
  ),
  11: BabyGrowthInfo(
    week: 11,
    sizeComparison: 'About the size of a lime',
    lengthCm: '~4.1 cm',
    weightGrams: '~7 g',
    milestoneSummary: 'Fingers and toes separate cleanly, and baby begins practicing tiny stretches and kicks.',
    emoji: '🍋',
  ),
  12: BabyGrowthInfo(
    week: 12,
    sizeComparison: 'About the size of a plum',
    lengthCm: '~5.4 cm',
    weightGrams: '~14 g',
    milestoneSummary: 'End of the first trimester approaches! Reflexes emerge and fingernails start forming.',
    emoji: '🍑',
  ),
  13: BabyGrowthInfo(
    week: 13,
    sizeComparison: 'About the size of a peach',
    lengthCm: '~7.4 cm',
    weightGrams: '~23 g',
    milestoneSummary: 'Welcome to the second trimester. Unique fingerprints begin forming on tiny fingertips.',
    emoji: '🍑',
  ),
  14: BabyGrowthInfo(
    week: 14,
    sizeComparison: 'About the size of a lemon',
    lengthCm: '~8.7 cm',
    weightGrams: '~43 g',
    milestoneSummary: 'Baby can make gentle facial expressions and fine soft hair called lanugo starts appearing.',
    emoji: '🍋',
  ),
  15: BabyGrowthInfo(
    week: 15,
    sizeComparison: 'About the size of an apple',
    lengthCm: '~10.1 cm',
    weightGrams: '~70 g',
    milestoneSummary: 'Bones continue hardening and baby senses bright light filtering through closed eyelids.',
    emoji: '🍎',
  ),
  16: BabyGrowthInfo(
    week: 16,
    sizeComparison: 'About the size of an avocado',
    lengthCm: '~11.6 cm',
    weightGrams: '~100 g',
    milestoneSummary: 'Neck muscles grow stronger and early hearing structures inside the ears start working.',
    emoji: '🥑',
  ),
  17: BabyGrowthInfo(
    week: 17,
    sizeComparison: 'About the size of a pear',
    lengthCm: '~13.0 cm',
    weightGrams: '~140 g',
    milestoneSummary: 'Baby begins storing soft body fat for warmth and the umbilical cord grows thicker and stronger.',
    emoji: '🍐',
  ),
  18: BabyGrowthInfo(
    week: 18,
    sizeComparison: 'About the size of a sweet potato',
    lengthCm: '~14.2 cm',
    weightGrams: '~190 g',
    milestoneSummary: 'Tiny ears are settling into place and some parents begin noticing gentle early flutters.',
    emoji: '🍠',
  ),
  19: BabyGrowthInfo(
    week: 19,
    sizeComparison: 'About the size of a mango',
    lengthCm: '~15.3 cm',
    weightGrams: '~240 g',
    milestoneSummary:
        'A protective waxy coating called vernix covers baby’s delicate skin.',
    emoji: '🥭',
  ),
  20: BabyGrowthInfo(
    week: 20,
    sizeComparison: 'About the size of a banana',
    lengthCm: '~25.6 cm (head to heel)',
    weightGrams: '~300 g',
    milestoneSummary: 'Halfway milestone! Swallowing practice strengthens the digestive system and movements grow clearer.',
    emoji: '🍌',
  ),
  21: BabyGrowthInfo(
    week: 21,
    sizeComparison: 'About the size of a carrot',
    lengthCm: '~26.7 cm',
    weightGrams: '~360 g',
    milestoneSummary: 'Eyebrows and eyelids are more defined as kicks and rolls become more coordinated.',
    emoji: '🥕',
  ),
  22: BabyGrowthInfo(
    week: 22,
    sizeComparison: 'About the size of a papaya',
    lengthCm: '~27.8 cm',
    weightGrams: '~430 g',
    milestoneSummary: 'Baby’s sense of touch and grip grows stronger, reacting to soft sounds and vibrations.',
    emoji: '🍈',
  ),
  23: BabyGrowthInfo(
    week: 23,
    sizeComparison: 'About the size of a grapefruit',
    lengthCm: '~28.9 cm',
    weightGrams: '~500 g',
    milestoneSummary: 'Lungs are developing tiny air sacs and baby recognizes the familiar rhythm of your voice.',
    emoji: '🍊',
  ),
  24: BabyGrowthInfo(
    week: 24,
    sizeComparison: 'About the size of an ear of corn',
    lengthCm: '~30.0 cm',
    weightGrams: '~600 g',
    milestoneSummary: 'Inner ear balance develops and baby alternates between active play and restful sleep cycles.',
    emoji: '🌽',
  ),
  25: BabyGrowthInfo(
    week: 25,
    sizeComparison: 'About the size of a cauliflower',
    lengthCm: '~34.6 cm',
    weightGrams: '~660 g',
    milestoneSummary: 'More soft fat fills out baby’s cheeks while hair begins showing its early color and texture.',
    emoji: '🥦',
  ),
  26: BabyGrowthInfo(
    week: 26,
    sizeComparison: 'About the size of a head of lettuce',
    lengthCm: '~35.6 cm',
    weightGrams: '~760 g',
    milestoneSummary: 'Eyelids start opening soon and lungs practice gentle breathing motions with amniotic fluid.',
    emoji: '🥬',
  ),
  27: BabyGrowthInfo(
    week: 27,
    sizeComparison: 'About the size of a cabbage',
    lengthCm: '~36.6 cm',
    weightGrams: '~875 g',
    milestoneSummary: 'Final week of the second trimester. Brain tissue forms complex folds and sleep patterns deepen.',
    emoji: '🥬',
  ),
  28: BabyGrowthInfo(
    week: 28,
    sizeComparison: 'About the size of an eggplant',
    lengthCm: '~37.6 cm',
    weightGrams: '~1.0 kg',
    milestoneSummary: 'Welcome to the third trimester! Baby can blink, dream, and respond to gentle tummy taps.',
    emoji: '🍆',
  ),
  29: BabyGrowthInfo(
    week: 29,
    sizeComparison: 'About the size of a coconut',
    lengthCm: '~38.6 cm',
    weightGrams: '~1.15 kg',
    milestoneSummary: 'Muscles and lungs continue maturing rapidly as baby puts on steady healthy weight.',
    emoji: '🥥',
  ),
  30: BabyGrowthInfo(
    week: 30,
    sizeComparison: 'About the size of a large zucchini',
    lengthCm: '~39.9 cm',
    weightGrams: '~1.3 kg',
    milestoneSummary: 'Soft lanugo hair begins thinning while baby gets better at regulating body temperature.',
    emoji: '🥒',
  ),
  31: BabyGrowthInfo(
    week: 31,
    sizeComparison: 'About the size of a bunch of broccoli',
    lengthCm: '~41.1 cm',
    weightGrams: '~1.5 kg',
    milestoneSummary: 'All five senses are now active and baby processes sounds, tastes, and light more clearly.',
    emoji: '🥦',
  ),
  32: BabyGrowthInfo(
    week: 32,
    sizeComparison: 'About the size of a squash',
    lengthCm: '~42.4 cm',
    weightGrams: '~1.7 kg',
    milestoneSummary: 'Toenails and fingernails are nearly complete, and baby often starts turning head-down.',
    emoji: '🎃',
  ),
  33: BabyGrowthInfo(
    week: 33,
    sizeComparison: 'About the size of a pineapple',
    lengthCm: '~43.7 cm',
    weightGrams: '~1.9 kg',
    milestoneSummary: 'Bones strengthen further while the skull stays flexible to prepare for a smooth birth.',
    emoji: '🍍',
  ),
  34: BabyGrowthInfo(
    week: 34,
    sizeComparison: 'About the size of a cantaloupe',
    lengthCm: '~45.0 cm',
    weightGrams: '~2.15 kg',
    milestoneSummary: 'Central nervous system and lungs keep maturing nicely as movement space feels cozier.',
    emoji: '🍈',
  ),
  35: BabyGrowthInfo(
    week: 35,
    sizeComparison: 'About the size of a honeydew melon',
    lengthCm: '~46.2 cm',
    weightGrams: '~2.4 kg',
    milestoneSummary: 'Kidneys are fully developed and baby gains steady fat layers beneath smooth skin.',
    emoji: '🍈',
  ),
  36: BabyGrowthInfo(
    week: 36,
    sizeComparison: 'About the size of a papaya',
    lengthCm: '~47.4 cm',
    weightGrams: '~2.6 kg',
    milestoneSummary: 'Baby is practicing sucking and breathing rhythms daily and shedding most vernix.',
    emoji: '🥭',
  ),
  37: BabyGrowthInfo(
    week: 37,
    sizeComparison: 'About the size of a watermelon',
    lengthCm: '~48.6 cm',
    weightGrams: '~2.85 kg',
    milestoneSummary: 'Early term! Baby continues refining grip strength, coordination, and lung readiness.',
    emoji: '🍉',
  ),
  38: BabyGrowthInfo(
    week: 38,
    sizeComparison: 'About the size of a pumpkin',
    lengthCm: '~49.8 cm',
    weightGrams: '~3.1 kg',
    milestoneSummary: 'Most organs are ready for life outside the womb and baby settles lower in the pelvis.',
    emoji: '🎃',
  ),
  39: BabyGrowthInfo(
    week: 39,
    sizeComparison: 'About the size of a full-term melon',
    lengthCm: '~50.7 cm',
    weightGrams: '~3.3 kg',
    milestoneSummary: 'Full term! Baby keeps building gentle fat reserves and antibodies for those first weeks home.',
    emoji: '🍉',
  ),
  40: BabyGrowthInfo(
    week: 40,
    sizeComparison: 'About the size of a small jackfruit',
    lengthCm: '~51.2 cm',
    weightGrams: '~3.45 kg',
    milestoneSummary: 'Due date window has arrived! Remember every baby arrives on their own gentle timeline.',
    emoji: '🎉',
  ),
};

BabyGrowthInfo babyGrowthForWeek(int week) {
  final clamped = week.clamp(4, 40);
  return kBabyGrowthByWeek[clamped]!;
}

class PregnancyProgress {
  const PregnancyProgress({
    required this.estimatedDueDate,
    required this.gestationalDays,
    required this.weeks,
    required this.days,
    required this.trimester,
    required this.trimesterLabel,
    required this.daysToGo,
    required this.overallProgress,
    required this.babyGrowth,
  });

  final DateTime estimatedDueDate;
  final int gestationalDays;
  final int weeks;
  final int days;
  final int trimester;
  final String trimesterLabel;
  final int daysToGo;
  final double overallProgress;
  final BabyGrowthInfo babyGrowth;

  String get exactAgeLabel => 'Week $weeks, Day $days';
}

/// Computes gestational age, trimester, days remaining, and baby growth snapshot
/// from either an explicit [dueDate] (EDD) or [lmpDate] (Last Menstrual Period).
PregnancyProgress computePregnancyProgress({
  DateTime? dueDate,
  DateTime? lmpDate,
  DateTime? today,
}) {
  final now = today ?? DateTime.now();
  final todayOnly = DateTime(now.year, now.month, now.day);

  // Default EDD places a fresh profile at Week 17, Day 1 (120 gestational days)
  // to stay consistent with PreNest's default milestone state until Mother edits it.
  final DateTime edd;
  if (dueDate != null) {
    edd = DateTime(dueDate.year, dueDate.month, dueDate.day);
  } else if (lmpDate != null) {
    final lmp = DateTime(lmpDate.year, lmpDate.month, lmpDate.day);
    edd = lmp.add(const Duration(days: 280));
  } else {
    edd = todayOnly.add(const Duration(days: 160));
  }

  final rawDaysToGo = edd.difference(todayOnly).inDays;
  final rawGestationalDays = 280 - rawDaysToGo;
  final gestationalDays = rawGestationalDays.clamp(0, 294);
  final weeks = (gestationalDays ~/ 7).clamp(0, 42);
  final days = gestationalDays % 7;

  final int trimester;
  final String trimesterLabel;
  if (weeks <= 12) {
    trimester = 1;
    trimesterLabel = 'Trimester 1';
  } else if (weeks <= 27) {
    trimester = 2;
    trimesterLabel = 'Trimester 2';
  } else {
    trimester = 3;
    trimesterLabel = 'Trimester 3';
  }

  final progress = (gestationalDays / 280).clamp(0.0, 1.0);
  return PregnancyProgress(
    estimatedDueDate: edd,
    gestationalDays: gestationalDays,
    weeks: weeks,
    days: days,
    trimester: trimester,
    trimesterLabel: trimesterLabel,
    daysToGo: rawDaysToGo > 0 ? rawDaysToGo : 0,
    overallProgress: progress,
    babyGrowth: babyGrowthForWeek(weeks < 4 ? 4 : weeks),
  );
}
