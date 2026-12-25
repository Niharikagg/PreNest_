import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/extracted_field.dart';
import '../../core/models/verified_result.dart';
import '../cycle/cycle_tracker_provider.dart';
import '../cycle/pcos_lab_panel_provider.dart';
import '../cycle/pcos_self_check_provider.dart';
import '../insights/mood_state_insight_provider.dart';
import '../onboarding/mode_selection_state.dart';
import '../profile/profile_provider.dart';
import '../records/records_provider.dart';
import '../records/vitals_log_screen.dart';
import '../stage/stage_provider.dart';
import '../symptoms/symptom_day_log.dart';
import '../symptoms/symptom_log_repository.dart';
import '../trends/trend_models.dart';
import 'clinical_summary_builder.dart';
import 'lab_reference_ranges.dart';
import 'saved_doctor_questions_repository.dart';
import '../verify/lab_scan_questions.dart';
import '../verify/verify_controller.dart';
import '../trends/reference_range.dart';

export 'lab_reference_ranges.dart' show kStandardLabRanges;

/// Single item in the Measured Lab Facts section.
@immutable
class LabFactItem {
  final String testName;
  final String valueWithUnit;
  final String dateStr;
  final String referenceRange;
  final String statusLabel;
  final bool isFlagged;
  final bool isSyntheticDemo;
  final DateTime? sortDate;

  const LabFactItem({
    required this.testName,
    required this.valueWithUnit,
    required this.dateStr,
    required this.referenceRange,
    required this.statusLabel,
    this.isFlagged = false,
    this.isSyntheticDemo = false,
    this.sortDate,
  });
}

/// Single item in the Measured Vitals Facts section.
@immutable
class VitalFactItem {
  final String label;
  final String value;
  final String dateStr;
  final String category;
  final String? note;

  const VitalFactItem({
    required this.label,
    required this.value,
    required this.dateStr,
    required this.category,
    this.note,
  });
}

/// 6-Month Cycle & PCOD/PCOS summary data.
@immutable
class CycleSummaryData {
  final bool irregularCycleMode;
  final int averageCycleLength;
  final int currentCycleDay;
  final String lastPeriodDateStr;
  final String flowIntensity;
  final List<String> activeSymptoms;
  final int flaggedPcosCount;
  final int totalPcosCount;
  final List<String> flaggedPcosNames;
  final String patternSummary;

  const CycleSummaryData({
    required this.irregularCycleMode,
    required this.averageCycleLength,
    required this.currentCycleDay,
    required this.lastPeriodDateStr,
    required this.flowIntensity,
    required this.activeSymptoms,
    required this.flaggedPcosCount,
    required this.totalPcosCount,
    required this.flaggedPcosNames,
    required this.patternSummary,
  });
}

/// App observation item (strictly non-diagnostic).
@immutable
class AppObservationItem {
  final String category;
  final String title;
  final String detail;
  final bool isAttentionNeeded;

  const AppObservationItem({
    required this.category,
    required this.title,
    required this.detail,
    this.isAttentionNeeded = false,
  });
}

/// Uncertain or low-confidence item that requires clinical paper report verification.
@immutable
class UncertainItem {
  final String title;
  final String reason;
  final String confidencePercent;
  final String recommendation;

  const UncertainItem({
    required this.title,
    required this.reason,
    required this.confidencePercent,
    required this.recommendation,
  });
}

/// Aggregated doctor summary presentation model.
@immutable
class DoctorSummaryData {
  final String partnerName;
  final String partnerRole;
  final int partnerAge;
  final String bloodGroup;
  final String stageDisplayName;
  final String stageDescription;
  final DateTime generatedAt;
  final List<LabFactItem> measuredLabs;
  final List<VitalFactItem> measuredVitals;
  final CycleSummaryData cycleSummary;
  final List<AppObservationItem> appObservations;
  final List<UncertainItem> uncertainItems;
  final ClinicalSummary clinicalSummary;
  final bool clinicalSummaryLoading;
  final String? clinicalSummaryError;
  final List<String> autoQuestions;
  final List<String> customQuestions;

  const DoctorSummaryData({
    required this.partnerName,
    required this.partnerRole,
    required this.partnerAge,
    required this.bloodGroup,
    required this.stageDisplayName,
    required this.stageDescription,
    required this.generatedAt,
    required this.measuredLabs,
    required this.measuredVitals,
    required this.cycleSummary,
    required this.appObservations,
    required this.uncertainItems,
    required this.clinicalSummary,
    required this.clinicalSummaryLoading,
    required this.clinicalSummaryError,
    required this.autoQuestions,
    required this.customQuestions,
  });

  List<String> get allQuestions => [...autoQuestions, ...customQuestions];
}

/// Notifier allowing the user to add and remove custom questions for their doctor.
class CustomDoctorQuestionsNotifier extends AsyncNotifier<List<String>> {
  static const _initialQuestions = [
    'Are there specific preconception supplements or dosage adjustments recommended for our stage?',
  ];

  @override
  Future<List<String>> build() {
    return ref
        .watch(savedDoctorQuestionsRepositoryProvider)
        .getQuestions(initialQuestions: _initialQuestions);
  }

  Future<void> addQuestion(String question) async {
    final trimmed = question.trim();
    if (trimmed.isEmpty) return;
    final current =
        state.asData?.value ??
        await ref
            .read(savedDoctorQuestionsRepositoryProvider)
            .getQuestions(initialQuestions: _initialQuestions);
    if (current.contains(trimmed)) return;
    final updated = [...current, trimmed];
    await ref
        .read(savedDoctorQuestionsRepositoryProvider)
        .saveQuestions(updated);
    state = AsyncData(updated);
  }

  Future<void> removeQuestion(int index) async {
    final current =
        state.asData?.value ??
        await ref
            .read(savedDoctorQuestionsRepositoryProvider)
            .getQuestions(initialQuestions: _initialQuestions);
    if (index < 0 || index >= current.length) return;
    final updated = List<String>.from(current)..removeAt(index);
    await ref
        .read(savedDoctorQuestionsRepositoryProvider)
        .saveQuestions(updated);
    state = AsyncData(updated);
  }

  Future<void> clearQuestions() async {
    await ref
        .read(savedDoctorQuestionsRepositoryProvider)
        .saveQuestions(const []);
    state = const AsyncData([]);
  }
}

final customDoctorQuestionsProvider =
    AsyncNotifierProvider<CustomDoctorQuestionsNotifier, List<String>>(
      CustomDoctorQuestionsNotifier.new,
    );

String _formatShortDate(DateTime dt) {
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
  return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
}

/// Riverpod provider aggregating live data across all PreNest health providers into
/// a structured doctor-visit summary model.
final doctorSummaryProvider = Provider<DoctorSummaryData>((ref) {
  final couple = ref.watch(coupleProvider);
  final activePartner = couple.activePartner;
  final stage = ref.watch(stageProvider);
  final records = ref.watch(activePartnerRecordsProvider);
  final vitals = ref.watch(vitalsLogProvider);
  final cycleState = ref.watch(cycleTrackerProvider);
  final selfCheckState = ref.watch(pcosSelfCheckProvider);
  final labPanelState = ref.watch(pcosLabPanelProvider);
  final moodInsight = ref.watch(moodStateInsightProvider);
  final verifyState = ref.watch(verifyControllerProvider);
  final customQuestionsState = ref.watch(customDoctorQuestionsProvider);
  final customQuestions =
      customQuestionsState.asData?.value ?? const <String>[];
  final labScanQuestions = ref.watch(labScanQuestionsProvider);
  final symptomLogsState = ref.watch(symptomLogsProvider);
  final symptomLogs = symptomLogsState.asData?.value ?? const <SymptomDayLog>[];
  final reportsState = ref.watch(reportsByPersonProvider(activePartner.id));
  final reports = reportsState.asData?.value ?? const [];
  final savedQuestionInputs = [
    ...customQuestions,
    ...labScanQuestions.map((question) => '[${question.tag}] ${question.text}'),
  ];
  final clinicalSummary = const ClinicalSummaryBuilder().build(
    recentLogs: _recentLogs(symptomLogs),
    reports: reports.map(SavedLabReport.fromMedicalReport).toList(),
    savedQuestions: savedQuestionInputs,
  );
  final clinicalSummaryErrors = [
    if (symptomLogsState.hasError) 'Symptom history: ${symptomLogsState.error}',
    if (reportsState.hasError) 'Saved lab reports: ${reportsState.error}',
  ];

  // 1. MEASURED LAB & VITALS FACTS
  final measuredLabs = <LabFactItem>[];
  final seenTestNames = <String>{};
  final isPeriodMode =
      ref.read(modeSelectionProvider).activeMode(stage) ==
      PreNestMode.periodTracker;

  final parameterRanges = <String, String>{};
  for (final parameter in trendParametersFor(
    activePartner,
    periodMode: isPeriodMode,
  )) {
    if (parameter.referenceRange != null &&
        parameter.referenceRange!.isNotEmpty) {
      parameterRanges[parameter.testName] = parameter.referenceRange!;
    }
  }
  parameterRanges.addAll(kStandardLabRanges);

  // Pull latest verified lab records for active partner
  final grouped = <String, List<VerifiedResult>>{};
  for (final r in records) {
    grouped.putIfAbsent(r.testNameStd, () => []).add(r);
  }

  for (final entry in grouped.entries) {
    final list = entry.value..sort((a, b) => a.date.compareTo(b.date));
    final latest = list.last;
    final stdRange =
        kStandardLabRanges[latest.testNameStd] ??
        parameterRanges[latest.testNameStd] ??
        'Printed range on report';
    final referenceRange = ReferenceRange.parse(stdRange);
    final isFlagged =
        latest.value.isFinite &&
        referenceRange != null &&
        !referenceRange.contains(latest.value);
    measuredLabs.add(
      LabFactItem(
        testName: latest.testNameStd,
        valueWithUnit: '${latest.value} ${latest.unit}',
        dateStr: _formatShortDate(latest.date),
        referenceRange: stdRange,
        statusLabel: latest.status == VerificationStatus.confirmed
            ? 'Confirmed'
            : 'Corrected',
        isFlagged: isFlagged,
        isSyntheticDemo: latest.provenance == RecordProvenance.syntheticDemo,
        sortDate: latest.date,
      ),
    );
    seenTestNames.add(latest.testNameStd.toLowerCase());
  }

  measuredLabs.sort((a, b) {
    if (a.isFlagged != b.isFlagged) {
      return b.isFlagged ? -1 : 1;
    }
    return (b.sortDate ?? DateTime.now()).compareTo(
      a.sortDate ?? DateTime.now(),
    );
  });

  final flaggedVerifiedLabs = measuredLabs
      .where((lab) => lab.isFlagged)
      .toList();

  // Pull logged PCOS lab markers if not already in measuredLabs
  for (final marker in labPanelState.loggedMarkers) {
    if (!seenTestNames.contains(marker.name.toLowerCase())) {
      final isOutside = marker.rangeStatus == PcosRangeStatus.outsideRange;
      measuredLabs.add(
        LabFactItem(
          testName: marker.name,
          valueWithUnit: '${marker.value} ${marker.activeUnit}',
          dateStr: marker.loggedDate != null
              ? _formatShortDate(marker.loggedDate!)
              : 'Logged',
          referenceRange: marker.activeReferenceRange,
          statusLabel: marker.rangeStatusLabel,
          isFlagged: isOutside,
        ),
      );
      seenTestNames.add(marker.name.toLowerCase());
    }
  }

  // Pull Vitals (latest BP & Weight)
  final measuredVitals = <VitalFactItem>[];
  if (vitals.isNotEmpty) {
    final latestVital = vitals.first;
    measuredVitals.add(
      VitalFactItem(
        label: 'Blood Pressure',
        value: '${latestVital.systolicBp}/${latestVital.diastolicBp} mmHg',
        dateStr: _formatShortDate(latestVital.recordedAt),
        category: latestVital.bpCategory,
        note: latestVital.note,
      ),
    );
    measuredVitals.add(
      VitalFactItem(
        label: 'Body Weight',
        value: '${latestVital.weightKg.toStringAsFixed(1)} kg',
        dateStr: _formatShortDate(latestVital.recordedAt),
        category: 'Logged vital',
        note: null,
      ),
    );
  }

  // 2. 6-MONTH CYCLE & PCOD/PCOS SUMMARY
  final flaggedNames = <String>[];
  for (final ind in kPcosSelfCheckIndicators) {
    if (selfCheckState.selectedIds.contains(ind.id)) {
      flaggedNames.add(ind.title);
    }
  }

  final cycleSummary = CycleSummaryData(
    irregularCycleMode: cycleState.irregularCycleMode,
    averageCycleLength: cycleState.averageCycleLength,
    currentCycleDay: cycleState.currentCycleDay,
    lastPeriodDateStr: _formatShortDate(cycleState.lastPeriodStartDate),
    flowIntensity: cycleState.flowIntensity,
    activeSymptoms: cycleState.selectedSymptoms.toList(),
    flaggedPcosCount: selfCheckState.selectedCount,
    totalPcosCount: selfCheckState.totalCount,
    flaggedPcosNames: flaggedNames,
    patternSummary: selfCheckState.patternSummary,
  );

  // 3. APP OBSERVATIONS (NON-DIAGNOSTIC)
  final observations = <AppObservationItem>[];

  // Stage milestone observation
  observations.add(
    AppObservationItem(
      category: 'Stage & Milestone',
      title: '${stage.displayName} Stage Active',
      detail: stage.description,
      isAttentionNeeded: false,
    ),
  );

  // Lab trend observation (soft-label notes without diagnostic wording)
  final outsideLabs = labPanelState.loggedMarkers
      .where((m) => m.rangeStatus == PcosRangeStatus.outsideRange)
      .toList();
  final outsideNames = outsideLabs.map((m) => m.name.toLowerCase()).toSet();
  if (outsideLabs.isNotEmpty) {
    for (final lab in outsideLabs) {
      observations.add(
        AppObservationItem(
          category: 'Lab Value Observation',
          title: '${lab.name}: Value Outside Printed Range',
          detail:
              'Recorded at ${lab.value} ${lab.activeUnit} (Printed reference range: ${lab.activeReferenceRange}). '
              'Soft-label observation only — please discuss clinical correlation with your physician.',
          isAttentionNeeded: true,
        ),
      );
    }
  } else if (flaggedVerifiedLabs.isEmpty) {
    observations.add(
      const AppObservationItem(
        category: 'Lab Value Observation',
        title: 'Logged Metabolic & Hormone Markers',
        detail: 'Logged parameters appear consistent with standard printed reference ranges.',
        isAttentionNeeded: false,
      ),
    );
  }

  for (final lab in flaggedVerifiedLabs) {
    if (!outsideNames.contains(lab.testName.toLowerCase())) {
      observations.add(
        AppObservationItem(
          category: 'Verified Lab Observation',
          title: '${lab.testName}: Outside Reference Range',
          detail:
              '${lab.valueWithUnit} recorded on ${lab.dateStr} (Printed reference range: ${lab.referenceRange}). '
              'Soft-label observation only — please discuss clinical correlation with your physician.',
          isAttentionNeeded: true,
        ),
      );
    }
  }

  // Current synthesized state summary from moodStateInsightProvider
  observations.add(
    AppObservationItem(
      category: 'Synthesized Well-being',
      title: 'Current State: ${moodInsight.activeMood}',
      detail:
          '${moodInsight.stateSummary}. Guidance: ${moodInsight.professionalGuidance}',
      isAttentionNeeded: false,
    ),
  );

  // 4. UNCERTAIN / NEEDS-REVIEW ITEMS
  final uncertainList = <UncertainItem>[];

  for (final field in verifyState.fields) {
    final isLowConfidence = field.confidence < 0.8;
    final isMissingDate = field.date == null;
    final isNeedsReview = field.status == ExtractionStatus.needsReview;

    if (isLowConfidence || isMissingDate || isNeedsReview) {
      final name = field.testNameStd ?? field.testNameRaw;
      final reasons = <String>[];
      if (isLowConfidence) {
        reasons.add(
          'Low OCR extraction confidence (${(field.confidence * 100).toInt()}%)',
        );
      }
      if (isMissingDate) {
        reasons.add('Missing report date');
      }
      if (isNeedsReview) {
        reasons.add('Flagged for manual review during import');
      }

      uncertainList.add(
        UncertainItem(
          title: name,
          reason: reasons.join('; '),
          confidencePercent: '${(field.confidence * 100).toInt()}%',
          recommendation:
              'Double-check value (${field.value ?? "N/A"} ${field.unit ?? ""}) against original printed paper report.',
        ),
      );
    }
  }

  // 5. QUESTIONS TO ASK YOUR DOCTOR
  final autoQuestions = <String>[];
  final seenQ = <String>{};

  void addQ(String q) {
    final trimmed = q.trim();
    if (trimmed.isNotEmpty && !seenQ.contains(trimmed.toLowerCase())) {
      seenQ.add(trimmed.toLowerCase());
      autoQuestions.add(trimmed);
    }
  }

  // From out-of-range labs
  for (final lab in outsideLabs) {
    addQ(
      'My ${lab.name} reading was ${lab.value} ${lab.activeUnit} (printed range: ${lab.activeReferenceRange}). What follow-up evaluation or lifestyle adjustments do you advise?',
    );
  }

  // From verified labs outside printed reference ranges
  for (final lab in flaggedVerifiedLabs) {
    if (!outsideNames.contains(lab.testName.toLowerCase()) &&
        !seenQ.contains(lab.testName.toLowerCase())) {
      addQ(
        'My ${lab.testName} reading was ${lab.valueWithUnit} (printed range: ${lab.referenceRange}) on ${lab.dateStr}. What follow-up evaluation or lifestyle adjustments do you advise?',
      );
      seenQ.add(lab.testName.toLowerCase());
    }
  }

  // From PCOS Self-Check
  for (final q in selfCheckState.gynaecologistQuestions) {
    addQ(q);
  }

  // From Mood & Stage Insight
  for (final q in moodInsight.doctorQuestions) {
    addQ(q);
  }

  for (final question in labScanQuestions) {
    addQ('[${question.tag}] ${question.text}');
  }
  for (final question in clinicalSummary.doctorQuestions) {
    if (question.startsWith('[From ') &&
        !savedQuestionInputs.contains(question)) {
      addQ(question);
    }
  }

  return DoctorSummaryData(
    partnerName: activePartner.name,
    partnerRole: activePartner.role,
    partnerAge: activePartner.age,
    bloodGroup: activePartner.bloodGroup,
    stageDisplayName: stage.displayName,
    stageDescription: stage.description,
    generatedAt: DateTime.now(),
    measuredLabs: measuredLabs,
    measuredVitals: measuredVitals,
    cycleSummary: cycleSummary,
    appObservations: observations,
    uncertainItems: uncertainList,
    clinicalSummary: clinicalSummary,
    clinicalSummaryLoading:
        symptomLogsState.isLoading || reportsState.isLoading,
    clinicalSummaryError: clinicalSummaryErrors.isEmpty
        ? null
        : clinicalSummaryErrors.join('\n'),
    autoQuestions: autoQuestions,
    customQuestions: customQuestions,
  );
});

List<SymptomDayLog> _recentLogs(List<SymptomDayLog> logs) {
  final today = DateTime.now();
  final cutoff = SymptomDayLog.dateKeyFor(
    today.subtract(const Duration(days: 29)),
  );
  final todayKey = SymptomDayLog.dateKeyFor(today);
  return logs
      .where(
        (log) =>
            log.dateKey.compareTo(cutoff) >= 0 &&
            log.dateKey.compareTo(todayKey) <= 0,
      )
      .toList(growable: false);
}
