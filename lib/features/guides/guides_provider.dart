import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../stage/stage.dart';
import '../stage/stage_provider.dart';

/// Audit state for medical content. Keep the enum values stable so content can
/// be filtered or reviewed without relying on presentation labels.
enum ContentVerificationStatus {
  verified,
  needsReview,
  regionSpecific,
  outdated,
  expertReviewRequired,
}

extension ContentVerificationStatusLabel on ContentVerificationStatus {
  String get label => switch (this) {
    ContentVerificationStatus.verified => 'VERIFIED',
    ContentVerificationStatus.needsReview => 'NEEDS_REVIEW',
    ContentVerificationStatus.regionSpecific => 'REGION_SPECIFIC',
    ContentVerificationStatus.outdated => 'OUTDATED',
    ContentVerificationStatus.expertReviewRequired => 'EXPERT_REVIEW_REQUIRED',
  };
}

/// A reusable publication gate for all future medical articles.
///
/// These checks are deliberately data-layer only: reader-facing screens retain
/// their simple source attribution and non-diagnostic notice.
const List<String> kMedicalContentQualityChecks = [
  'Authoritative source identified',
  'Evidence verified',
  'Region applicability checked',
  'Clinically appropriate wording used',
  'No unsupported numerical claims',
  'No diagnosis or prescription',
  'User need validated',
];

/// Presentation and auditable-content model for source-linked health guides.
class GuideArticle {
  final String id;
  final String title;
  final String category;
  final double priority;
  final int displayOrder;
  final bool isUrgent;
  final String readTimeLabel;
  final String source;
  final String sourceUrl;
  final ContentVerificationStatus verificationStatus;
  final String lastReviewed;
  final String region;
  final bool reviewRequired;
  final String summary;
  final List<String> keyTakeaways;
  final String body;

  const GuideArticle({
    required this.id,
    required this.title,
    required this.category,
    required this.priority,
    required this.displayOrder,
    this.isUrgent = false,
    required this.readTimeLabel,
    required this.source,
    required this.sourceUrl,
    required this.verificationStatus,
    required this.lastReviewed,
    required this.region,
    required this.reviewRequired,
    required this.summary,
    required this.keyTakeaways,
    required this.body,
  });
}

const String _reviewedOn = '2026-11-27';

const List<GuideArticle> kSeedGuideArticles = [
  GuideArticle(
    id: 'danger_signs_108',
    title: 'Pregnancy Danger Signs',
    category: 'Pregnancy',
    priority: 10,
    displayOrder: 1,
    isUrgent: true,
    readTimeLabel: '3 min read',
    source: 'WHO warning signs; NHM India National Ambulance Service',
    sourceUrl:
        'https://nhm.gov.in/index1.php?lang=1&level=2&sublinkid=1217&lid=189',
    verificationStatus: ContentVerificationStatus.regionSpecific,
    lastReviewed: _reviewedOn,
    region: 'India emergency access; clinical guidance is global',
    reviewRequired: true,
    summary: 'Urgent medical information about symptoms in pregnancy that need immediate assessment. It is not a diagnostic tool.',
    keyTakeaways: [
      'Seek urgent care for heavy vaginal bleeding, seizures, severe headache with visual changes, fever, or fluid leaking from the vagina.',
      'A noticeable reduction or change in your baby\'s usual movements should be discussed urgently with your maternity care provider.',
      'If you are in India, 108 may connect to ambulance services in many states, but local availability and dispatch procedures vary.',
    ],
    body:
        'Urgent medical information: this guide flags symptoms that need prompt assessment; it cannot identify the cause or make a diagnosis. If you feel seriously unwell, seek emergency care now.\n\n'
        'Seek urgent medical evaluation for heavy vaginal bleeding; a seizure, fainting, or loss of consciousness; severe or persistent headache with blurred vision, flashing lights, or other visual changes; fever or chills with feeling unwell; a gush or ongoing leak of fluid from the vagina; trouble breathing; or severe abdominal pain.\n\n'
        'Changes in fetal movement: do not rely on a universal number of kicks. A noticeable reduction or change in your baby\'s usual movements should be discussed urgently with your maternity care provider. If they have given you a movement-counting method, follow their instructions.\n\n'
        'Emergency plan in India: 108 may connect to emergency ambulance services in many states, but service availability and response procedures are local. Call 108 where it is the local ambulance number, call your local emergency service, or go to the nearest emergency obstetric facility. Do not delay urgent care while arranging documents or transport.',
  ),
  GuideArticle(
    id: 'postpartum_warning_signs',
    title: 'Postpartum Warning Signs',
    category: 'Postpartum',
    priority: 10,
    displayOrder: 2,
    isUrgent: true,
    readTimeLabel: '3 min read',
    source: 'WHO - World Health Day 2025 key messages',
    sourceUrl:
        'https://www.who.int/campaigns/world-health-day/2025/key-messages',
    verificationStatus: ContentVerificationStatus.verified,
    lastReviewed: _reviewedOn,
    region: 'Global',
    reviewRequired: false,
    summary: 'Urgent medical information for the weeks after birth. These warning signs need prompt professional assessment, not self-diagnosis.',
    keyTakeaways: [
      'Get immediate help for heavy bleeding or large clots, chest pain, difficulty breathing, seizures, or severe headache with visual changes.',
      'Fever, worsening pain, foul-smelling discharge, or a red, swollen, draining wound may need urgent assessment.',
      'Thoughts of self-harm or harming the baby, hallucinations, delusions, or severe confusion are emergencies.',
    ],
    body:
        'Urgent medical information: complications can occur after a vaginal birth or a caesarean birth. This guide is not a diagnosis and should not replace emergency assessment.\n\n'
        'Seek immediate medical help for heavy bleeding or large clots; chest pain; fast or difficult breathing; seizures; severe or persistent headache with blurred vision or other visual changes; high fever or feeling very unwell; or severe abdominal pain.\n\n'
        'Contact an urgent maternity or medical service for increasing pain, foul-smelling vaginal discharge, or a wound that is red, swollen, opening, draining, or not healing. Follow the clinician\'s wound-care instructions after a caesarean birth.\n\n'
        'Mental-health emergency: get urgent professional help now if there are thoughts of self-harm or harming the baby, hallucinations, delusions, severe confusion, or immediate danger. Do not stay alone with these symptoms; ask a trusted person to help contact emergency care.',
  ),
  GuideArticle(
    id: 'anc_visit_checklist',
    title: 'ANC Visit Preparation',
    category: 'Pregnancy',
    priority: 9.5,
    displayOrder: 3,
    readTimeLabel: '3 min read',
    source: 'National Health Mission India - PMSMA',
    sourceUrl: 'https://nhm.gov.in/nhm_live/index1.php?lang=1&level=3&lid=689&sublinkid=1308',
    verificationStatus: ContentVerificationStatus.regionSpecific,
    lastReviewed: _reviewedOn,
    region: 'India',
    reviewRequired: false,
    summary: 'A practical folder and question list for antenatal care visits, following the schedule set by your maternity team.',
    keyTakeaways: [
      'Take your Mother and Child Protection (MCP) card, previous scan reports, laboratory reports, and current medicines or supplements.',
      'Write down symptoms, questions, blood-pressure or weight records, and any concerns about fetal growth or movement.',
      'Follow the visit schedule given by your healthcare provider. PMSMA is an additional India-specific service at designated public facilities.',
    ],
    body:
        'ANC visits help your maternity team monitor your health and your baby\'s growth. Follow the schedule they give you; it may differ according to your stage of pregnancy, health history, and any concerns.\n\n'
        'Bring: your MCP card if you have one; previous ultrasound or scan reports; recent blood or urine reports; current prescriptions and the actual medicines or supplements you take; and a written list of symptoms and questions. If you monitor blood pressure or weight at home, bring those records too.\n\n'
        'Useful questions include: Is my blood pressure and weight trend okay for me? How is the baby\'s growth progressing? Which warning signs should prompt a call before my next visit? Are there changes to my medicines or supplements?\n\n'
        'PMSMA: in India, designated government facilities offer a fixed-day ANC service on the 9th of each month, particularly in the second and third trimesters. This programme does not replace your individual ANC plan or urgent care between visits.',
  ),
  GuideArticle(
    id: 'pregnancy_nutrition_indian',
    title: 'Pregnancy Nutrition',
    category: 'Pregnancy',
    priority: 9,
    displayOrder: 4,
    readTimeLabel: '4 min read',
    source: 'WHO - Nutrition counselling during pregnancy',
    sourceUrl: 'https://www.who.int/tools/elena/interventions/nutrition-counselling-pregnancy',
    verificationStatus: ContentVerificationStatus.verified,
    lastReviewed: _reviewedOn,
    region: 'Global; Indian food examples',
    reviewRequired: false,
    summary: 'Balanced, practical Indian meal ideas with food-safety reminders and support for prescribed prenatal supplements.',
    keyTakeaways: [
      'Aim for a varied diet with vegetables, fruit, whole grains, pulses or other protein foods, and pasteurized dairy or suitable alternatives.',
      'Indian meal ideas such as dal with roti, khichdi with vegetables, curd with fruit, eggs, fish, paneer, tofu, and beans can be adapted to preference and budget.',
      'Food supports pregnancy but does not replace supplements or dietary advice prescribed by your maternity team.',
    ],
    body:
        'Pregnancy nutrition is about a varied, nourishing diet, not a fixed meal plan or eating for two. WHO describes a healthy pregnancy diet as adequate energy, protein, vitamins, and minerals from varied foods such as vegetables, fruit, whole grains, beans, nuts, meat, fish, and pasteurized dairy products. Your needs and any supplements should be discussed with your maternity team.\n\n'
        'Indian meal ideas: vegetarian options can include dal, chana, rajma, soy, paneer, curd, vegetables, fruit, and whole grains. If you eat animal foods, well-cooked eggs, poultry, fish, or meat can be included. These are examples, not universal requirements; choose foods that are available, affordable, culturally familiar, and suitable for you.\n\n'
        'Across trimesters: small, frequent meals may be easier with nausea. Later in pregnancy, fibre-rich foods and fluids may help with constipation. Include protein-containing foods regularly and take folic acid, iron, calcium, or other supplements only as prescribed. Avoid starting herbal remedies or high-dose supplements without clinical advice.\n\n'
        'Food safety: use pasteurized dairy, wash produce, and cook meat, eggs, fish, and seafood thoroughly. Ask a clinician or local public-health service about fish choices and portions in your area, especially if you regularly eat large predatory fish.',
  ),
  GuideArticle(
    id: 'iron_rich_indian_meals',
    title: 'Iron & Anaemia',
    category: 'Pregnancy',
    priority: 9,
    displayOrder: 5,
    readTimeLabel: '4 min read',
    source: 'WHO - Daily iron and folic acid supplementation during pregnancy',
    sourceUrl:
        'https://www.who.int/tools/elena/interventions/daily-iron-pregnancy',
    verificationStatus: ContentVerificationStatus.verified,
    lastReviewed: _reviewedOn,
    region: 'Global; Indian food examples',
    reviewRequired: false,
    summary: 'Food ideas that can support iron intake alongside prescribed iron and folic-acid supplements; it is not treatment for anaemia.',
    keyTakeaways: [
      'Pulses, beans, leafy vegetables, whole grains, meat, fish, and eggs can contribute iron, depending on your diet.',
      'Vitamin-C-containing foods such as citrus fruit, guava, amla, tomatoes, or capsicum can support absorption of plant-source iron.',
      'Tea and coffee can reduce iron absorption. Follow your healthcare provider or pharmacist\'s advice on the timing of meals, calcium, and iron supplements.',
    ],
    body:
        'Anaemia needs clinical assessment and treatment. Food can support iron intake, but it does not replace prescribed iron and folic-acid supplementation, blood tests, or follow-up. WHO recommends daily iron and folic acid supplementation during pregnancy; the right product and dose for you should come from your healthcare provider.\n\n'
        'Food ideas: black chana, rajma, lentils, beans, leafy vegetables, ragi, bajra, eggs, meat, or fish may contribute iron depending on your eating pattern. Pairing plant-source iron foods with vitamin-C-containing foods such as lemon, amla, guava, tomatoes, or capsicum can support absorption.\n\n'
        'Tea and coffee can reduce absorption of non-haem iron from food. Rather than using a universal timing rule, ask your healthcare provider or pharmacist how to space tea, coffee, calcium, meals, and your prescribed iron supplement. Do not stop or change an iron supplement because of nausea, constipation, or another side effect without asking for advice; alternatives may be available.',
  ),
  GuideArticle(
    id: 'postpartum_recovery_breastfeeding',
    title: 'Recovery & Breastfeeding',
    category: 'Postpartum',
    priority: 9,
    displayOrder: 6,
    readTimeLabel: '4 min read',
    source: 'WHO - Early initiation of breastfeeding',
    sourceUrl:
        'https://www.who.int/tools/elena/interventions/early-breastfeeding',
    verificationStatus: ContentVerificationStatus.verified,
    lastReviewed: _reviewedOn,
    region: 'Global',
    reviewRequired: false,
    summary: 'Early skin-to-skin contact, breastfeeding support, and flexible recovery guidance for the first weeks after birth.',
    keyTakeaways: [
      'When medically possible, early skin-to-skin contact and breastfeeding within the first hour are encouraged with staff support.',
      'Colostrum is the first milk and provides important protective factors for newborns.',
      'Rest whenever possible, accept practical support, and follow your own clinician\'s advice about wound care, activity, and lifting after a caesarean birth.',
    ],
    body:
        'The first weeks after birth involve recovery, feeding, and adjustment. Rest whenever possible and accept practical support with meals, household tasks, and baby care while your body recovers.\n\n'
        'Breastfeeding: WHO recommends supporting early and uninterrupted skin-to-skin contact as soon as possible after birth and helping mothers begin breastfeeding within the first hour when medically possible. Colostrum, the first milk, is rich in protective factors. If birth, illness, or separation changes the plan, ask the maternity team for feeding and expression support.\n\n'
        'Latch basics: bring baby close, with the body facing yours, and wait for a wide-open mouth before bringing baby to the breast. Ongoing nipple pain, concerns about milk transfer, or a baby who is not feeding well are good reasons to ask a lactation consultant or maternity clinician for help.\n\n'
        'Physical recovery: gentle care and hygiene can help comfort after vaginal birth. After a caesarean birth, keep follow-up appointments and follow your clinician\'s instructions for the incision, activity, driving, and lifting. Restrictions are individual rather than a universal time or weight rule. See urgent care for warning signs such as heavy bleeding, fever, worsening pain, or wound concerns.',
  ),
  GuideArticle(
    id: 'postpartum_mental_health',
    title: 'Emotional Wellbeing',
    category: 'Postpartum',
    priority: 8.5,
    displayOrder: 7,
    readTimeLabel: '4 min read',
    source: 'MoHFW India - Tele-MANAS',
    sourceUrl: 'https://telemanas.mohfw.gov.in/',
    verificationStatus: ContentVerificationStatus.regionSpecific,
    lastReviewed: _reviewedOn,
    region: 'India; general wellbeing guidance is global',
    reviewRequired: true,
    summary: 'Support for common emotional changes after birth, when to contact a professional, and India-specific Tele-MANAS contact details.',
    keyTakeaways: [
      'Tearfulness, irritability, or anxiety can occur in the first days after birth. Severe, worsening, or persistent symptoms deserve professional support.',
      'Symptoms that interfere with daily life, become severe, or persist beyond about two weeks should prompt contact with a healthcare professional.',
      'In India, Tele-MANAS lists 14416 and 1-800-891-4416. Check the official service for current availability.',
    ],
    body:
        'Many people have a wide range of emotions after birth. The term "baby blues" is often used for short-lived tearfulness, irritability, worry, or feeling overwhelmed in the first days. These experiences are not a diagnosis.\n\n'
        'Please contact an obstetrician, family doctor, mental-health professional, or other qualified clinician if symptoms are severe, worsening, interfere with caring for yourself or the baby, or persist beyond about two weeks. Help is available, and seeking it is not a personal failure.\n\n'
        'Urgent pathway: thoughts of self-harm or harming the baby, hallucinations, delusions, severe confusion, or immediate danger require urgent professional help now. Ask a trusted person to stay with you and contact emergency services or the nearest emergency department.\n\n'
        'India: the official Tele-MANAS service lists 14416 and 1-800-891-4416 for tele-mental-health support. The service information can change, so check the official Tele-MANAS website or use local emergency services when there is immediate danger.',
  ),
  GuideArticle(
    id: 'folic_acid_preconception',
    title: 'Preconception & Folic Acid',
    category: 'Planning',
    priority: 8.5,
    displayOrder: 8,
    readTimeLabel: '3 min read',
    source: 'WHO - Periconceptional folic acid supplementation',
    sourceUrl:
        'https://www.who.int/tools/elena/interventions/folate-periconceptional',
    verificationStatus: ContentVerificationStatus.verified,
    lastReviewed: _reviewedOn,
    region: 'Global',
    reviewRequired: false,
    summary: 'A practical preconception conversation guide, including WHO folic-acid guidance and individualized health review.',
    keyTakeaways: [
      'WHO recommends 400 micrograms of folic acid daily from when you begin trying to conceive until 12 weeks of pregnancy.',
      'Review current medicines, chronic conditions, vaccines, and family or genetic history with a clinician before pregnancy where possible.',
      'Preconception tests are selected for your medical history, risks, and clinician assessment; they are not one universal mandatory panel.',
    ],
    body:
        'Planning before pregnancy can make it easier to review health needs and medications with a clinician. Do not stop prescribed medicines or contraception without medical advice.\n\n'
        'Folic acid: WHO recommends 400 micrograms daily from the time you begin trying to conceive until 12 weeks of gestation to help prevent neural tube defects. People with a previous neural-tube-defect-affected pregnancy may be offered a higher dose by a clinician; do not self-prescribe a high dose.\n\n'
        'Use a preconception visit to discuss current medicines and supplements, long-term health conditions, vaccinations, menstrual or fertility concerns, and family or genetic history. Testing such as a blood count, thyroid testing, blood group, or immunity testing may be useful for some people, but depends on individual history, risk factors, and clinical assessment.\n\n'
        'If you have diabetes, epilepsy, thyroid disease, high blood pressure, kidney disease, a previous complicated pregnancy, or take regular medicines, arrange a tailored review before trying to conceive if possible.',
  ),
  GuideArticle(
    id: 'pcod_pcos_low_gi',
    title: 'PCOS & Healthy Habits',
    category: 'Period & PCOS',
    priority: 8,
    displayOrder: 9,
    readTimeLabel: '4 min read',
    source: '2023 International Evidence-based PCOS Guideline',
    sourceUrl: 'https://www.asrm.org/practice-guidance/practice-committee-documents/recommendations-from-the-2023-international-evidence-based-guideline-for-the-assessment-and-management-of-polycystic-ovary-syndrome/',
    verificationStatus: ContentVerificationStatus.verified,
    lastReviewed: _reviewedOn,
    region: 'Global',
    reviewRequired: false,
    summary: 'An evidence-based introduction to PCOS, sustainable lifestyle support, and when medical evaluation is important.',
    keyTakeaways: [
      'PCOS is a hormonal condition that can involve irregular ovulation, higher androgen levels, and metabolic concerns including insulin resistance.',
      'Healthy eating, regular physical activity, and behavioural support can improve general and metabolic health; no single diet pattern is proven best for everyone with PCOS.',
      'Lifestyle changes support care but do not replace evaluation or treatment for irregular periods, fertility concerns, excess hair growth, acne, or metabolic risk.',
    ],
    body:
        'Polycystic ovary syndrome (PCOS) is a hormonal condition. It can involve irregular ovulation, clinical or biochemical signs of higher androgen levels, and metabolic concerns including insulin resistance. A clinician makes the diagnosis after considering symptoms and ruling out other causes; this guide cannot diagnose PCOS.\n\n'
        'Supportive habits: the 2023 international guideline recommends lifestyle intervention, including healthy eating and physical activity, for general and metabolic health in people with PCOS. Choose changes that are sustainable, enjoyable, culturally appropriate, and affordable, such as regular movement and meals built around vegetables, fruit, pulses, whole grains, and protein foods.\n\n'
        'There is no evidence that one specific diet composition is best for every PCOS outcome. Avoid restrictive plans or rules that claim to treat PCOS by themselves. A dietitian or clinician can help tailor goals to your preferences, health conditions, and medicines.\n\n'
        'Seek medical evaluation for markedly irregular or absent periods, troubling acne or excess hair growth, fertility concerns, or symptoms of high blood sugar. Treatment choices are individualized and may include medical care as well as lifestyle support.',
  ),
  GuideArticle(
    id: 'partner_labor_support',
    title: 'Labour, Birth & Early-Days Support',
    category: 'Partner',
    priority: 7.5,
    displayOrder: 10,
    readTimeLabel: '3 min read',
    source: 'ACOG - How to Tell When Labor Begins',
    sourceUrl:
        'https://www.acog.org/womens-health/faqs/how-to-tell-when-labor-begins',
    verificationStatus: ContentVerificationStatus.verified,
    lastReviewed: _reviewedOn,
    region: 'Global; local maternity-team guidance takes priority',
    reviewRequired: false,
    summary: 'Gender-inclusive, practical ways a partner can prepare, communicate, comfort, and share care during labour and the early days.',
    keyTakeaways: [
      'Follow the maternity team\'s instructions about when to call or come to hospital; contraction-timing rules such as 5-1-1 are not universal.',
      'Pack documents, contact numbers, comfortable clothing, and baby essentials before the due period.',
      'Urgent symptoms such as heavy bleeding, broken waters, severe constant pain, or reduced fetal movement need medical advice regardless of contraction timing.',
    ],
    body:
        'A partner can make labour and the early days more manageable through preparation, calm communication, and practical help. Support does not depend on gender or relationship role.\n\n'
        'Before labour: help pack the hospital bag with identification, the MCP card or maternity records, medications, comfortable clothing, phone chargers, and newborn essentials. Keep transport and maternity-unit contact plans easy to find.\n\n'
        'During labour: follow the maternity team\'s instructions for when to call or come to hospital. Some people are taught contraction-timing rules such as 5-1-1, but these are not universal. Offer reassurance, sips of water if permitted, position changes, comfort measures approved by the care team, and clear communication of the birthing person\'s preferences.\n\n'
        'Do not wait for a timing rule if waters break, bleeding is heavy, pain is severe and constant, the baby is moving less often, or another urgent warning sign occurs. In the early days, practical help with meals, household tasks, diapering, soothing, and appointments can make recovery and feeding support more sustainable.',
  ),
  GuideArticle(
    id: 'male_fertility_preconception',
    title: 'Male Preconception & Fertility',
    category: 'Partner',
    priority: 6.5,
    displayOrder: 11,
    readTimeLabel: '3 min read',
    source:
        'AUA/ASRM Guideline - Diagnosis and treatment of infertility in men',
    sourceUrl: 'https://www.asrm.org/practice-guidance/practice-committee-documents/diagnosis-and-treatment-of-infertility-in-men-auaasrm-guideline-part-i-2020/',
    verificationStatus: ContentVerificationStatus.verified,
    lastReviewed: _reviewedOn,
    region: 'Global',
    reviewRequired: false,
    summary: 'Evidence-aware preconception habits and appropriate evaluation, without blaming either partner or promising unproven supplements.',
    keyTakeaways: [
      'Avoid tobacco, recreational drugs, and anabolic steroids or testosterone when trying to preserve fertility; discuss medicines with a clinician.',
      'Support general health through regular activity, a sustainable weight, chronic-condition care, and avoiding harmful alcohol use.',
      'Do not assume vitamins, antioxidants, or other supplements improve fertility; guideline evidence is not reliable enough to recommend specific products.',
    ],
    body:
        'Fertility is shared and complex. It is not helpful to assign blame or assume a cause without evaluation. If pregnancy is taking longer than expected or there is a known health concern, both partners may benefit from appropriate clinical advice.\n\n'
        'Helpful general-health steps include avoiding tobacco and recreational drugs, avoiding anabolic steroids or testosterone when trying to preserve fertility, maintaining regular physical activity and a sustainable weight, managing chronic conditions, and discussing regular medicines with a clinician. Limit harmful alcohol use and seek support if changing alcohol or drug use is difficult.\n\n'
        'Evidence about many specific lifestyle exposures is limited. Avoid presenting laptop heat, hot showers, particular foods, or a sperm-development timetable as established fertility treatment. The AUA/ASRM guideline also finds no clear, reliable evidence to recommend specific vitamins, antioxidants, or nutritional supplements to improve fertility outcomes.\n\n'
        'A clinician can advise when semen analysis or specialist evaluation is appropriate and can review medicines, hormone concerns, prior surgery, infections, or other health factors. Do not start or stop hormone products or supplements as fertility treatment without qualified medical advice.',
  ),
];

class GuidesState {
  final String selectedCategory;
  final String searchQuery;
  final List<GuideArticle> articles;

  const GuidesState({
    this.selectedCategory = 'All',
    this.searchQuery = '',
    this.articles = kSeedGuideArticles,
  });

  GuidesState copyWith({
    String? selectedCategory,
    String? searchQuery,
    List<GuideArticle>? articles,
  }) {
    return GuidesState(
      selectedCategory: selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
      articles: articles ?? this.articles,
    );
  }
}

class GuidesNotifier extends Notifier<GuidesState> {
  @override
  GuidesState build() => const GuidesState();

  void setCategory(String category) {
    state = state.copyWith(selectedCategory: category);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }
}

final guidesProvider = NotifierProvider<GuidesNotifier, GuidesState>(() {
  return GuidesNotifier();
});

/// Computes articles matching search, category, and stage, with high-priority
/// content first. Priority is editorial prominence, never a risk score.
final filteredArticlesProvider = Provider<List<GuideArticle>>((ref) {
  final state = ref.watch(guidesProvider);
  final currentStage = ref.watch(stageProvider);

  final articles =
      state.articles.where((article) {
        if (state.searchQuery.trim().isNotEmpty) {
          final q = state.searchQuery.trim().toLowerCase();
          final inTitle = article.title.toLowerCase().contains(q);
          final inSummary = article.summary.toLowerCase().contains(q);
          final inBody = article.body.toLowerCase().contains(q);
          final inTakeaways = article.keyTakeaways.any(
            (takeaway) => takeaway.toLowerCase().contains(q),
          );
          final inSource = article.source.toLowerCase().contains(q);
          if (!inTitle && !inSummary && !inBody && !inTakeaways && !inSource) {
            return false;
          }
        }

        if (state.selectedCategory == 'All') return true;

        if (state.selectedCategory == 'For You') {
          return switch (currentStage) {
            PregnancyStage.plan =>
              article.category == 'Period & PCOS' ||
                  article.category == 'Planning',
            PregnancyStage.trying =>
              article.category == 'Planning' ||
                  article.category == 'Period & PCOS' ||
                  article.category == 'Partner',
            PregnancyStage.pregnancy =>
              article.category == 'Pregnancy' || article.category == 'Partner',
            PregnancyStage.postpartum =>
              article.category == 'Postpartum' || article.category == 'Partner',
          };
        }

        return article.category == state.selectedCategory;
      }).toList()..sort((a, b) {
        final priorityOrder = b.priority.compareTo(a.priority);
        if (priorityOrder != 0) return priorityOrder;
        return a.displayOrder.compareTo(b.displayOrder);
      });

  return articles;
});
