import '../../core/models/extracted_field.dart';
import '../../core/models/medical_report.dart';
import '../reports/extraction/normaliser.dart';

// ---------------------------------------------------------------------------
// Demo knobs. Adjust these three rules without hunting through the UI.
// ---------------------------------------------------------------------------

/// Auto-verify (green) requires extracted confidence at or above this value.
/// The score is [ExtractedField.confidence] from the existing OCR pipeline
/// (line confidence blended by [LabNormaliser]). Below this, the field is
/// yellow ("Low confidence") and needs one tap.
const double kScanAutoVerifyConfidence = 0.85;

/// A reading is an outlier when it is at least this many times the latest
/// saved value (or the reverse). 5x catches a missed decimal (HbA1c 58 vs 5.8)
/// and sudden 5x–10x jumps. Those fields are yellow ("Check decimal").
const double kScanOutlierJumpMultiple = 5.0;

/// Relative change vs the latest saved value that should add a doctor-visit
/// question. 0.15 means a 15% move. Crossing the test's typical range also
/// counts, even when the percent change is smaller.
const double kSignificantTrendDelta = 0.15;

enum ScanFieldTier { green, yellow, gray }

enum ScanFlagReason { lowConfidence, unitMismatch, checkDecimal }

/// One field after confidence gating against the latest saved report.
class ScanFieldAssessment {
  const ScanFieldAssessment({
    required this.tier,
    this.reason,
    this.priorValue,
    this.priorUnit,
    this.priorDate,
    this.normalizedValue,
    this.normalizedUnit,
  });

  final ScanFieldTier tier;
  final ScanFlagReason? reason;
  final double? priorValue;
  final String? priorUnit;
  final DateTime? priorDate;

  /// Set when the printed unit can be converted onto the prior / chart unit.
  /// The review screen shows this value and still asks for one tap.
  final double? normalizedValue;
  final String? normalizedUnit;

  String? get reasonLabel => switch (reason) {
    ScanFlagReason.lowConfidence => 'Low confidence',
    ScanFlagReason.unitMismatch => 'Unit mismatch',
    ScanFlagReason.checkDecimal => 'Check decimal',
    null => null,
  };

  bool get needsTap => tier == ScanFieldTier.yellow;
}

class PriorLabReading {
  const PriorLabReading({
    required this.value,
    required this.unit,
    required this.date,
    required this.testName,
  });

  final double value;
  final String unit;
  final DateTime date;
  final String testName;
}

/// Latest saved value for [testName], ignoring unit so we can normalize first.
PriorLabReading? latestPriorReading(
  List<MedicalReport> reports, {
  required String testName,
}) {
  final wanted = testName.trim().toLowerCase();
  if (wanted.isEmpty) return null;
  final sorted = List<MedicalReport>.of(reports)
    ..sort((a, b) => b.reportDate.compareTo(a.reportDate));
  for (final report in sorted) {
    for (final result in report.results) {
      if (result.testNameStd.trim().toLowerCase() == wanted &&
          result.value.isFinite) {
        return PriorLabReading(
          value: result.value,
          unit: result.unit,
          date: report.reportDate,
          testName: result.testNameStd,
        );
      }
    }
  }
  return null;
}

LabTestDefinition? labDefinitionFor(String testName) {
  final wanted = testName.trim().toLowerCase();
  if (wanted.isEmpty) return null;
  for (final definition in LabDictionary.definitions) {
    if (definition.canonicalName.toLowerCase() == wanted) return definition;
  }
  return null;
}

/// Chart unit for the 10 supported labs. Null for tests outside that panel.
const Map<String, String> kScanTrendUnits = {
  'hemoglobin': 'g/dL',
  'fasting blood sugar': 'mg/dL',
  'hba1c': '%',
  'fasting insulin': 'uIU/mL',
  'tsh': 'uIU/mL',
  'lh': 'mIU/mL',
  'fsh': 'mIU/mL',
  'prolactin': 'ng/mL',
  'amh': 'ng/mL',
  'serum testosterone': 'ng/dL',
};

String? trendUnitFor(String testName) =>
    kScanTrendUnits[testName.trim().toLowerCase()];

String compactLabUnit(String unit) {
  return normalizeLabUnit(unit);
}

/// Converts [value] between units of the same test.
/// Returns null when the units are unknown or not the same quantity.
///
/// Scales (tweak here if a lab's report uses a different convention):
/// - Hemoglobin: g/L = g/dL × 10
/// - Fasting glucose: mmol/L = mg/dL ÷ 18.0182
/// - HbA1c: mmol/mol = (% − 2.15) × 10.929
/// - Insulin: pmol/L = µIU/mL × 6.945; µIU/mL ≈ mIU/L
/// - TSH / LH / FSH: mIU/L ≈ µIU/mL ≈ IU/L
/// - AMH: pmol/L = ng/mL × 7.14
/// - Prolactin: mIU/L = ng/mL × 21.2; µg/L ≈ ng/mL
/// - Testosterone: nmol/L = ng/dL ÷ 28.84
double? convertLabValue({
  required String testName,
  required double value,
  required String fromUnit,
  required String toUnit,
}) {
  final from = compactLabUnit(fromUnit);
  final to = compactLabUnit(toUnit);
  if (from.isEmpty || to.isEmpty) return null;
  if (from == to) return value;

  final fromBase = _toBase(testName, from, value);
  if (fromBase == null) return null;
  return _fromBase(testName, to, fromBase);
}

bool unitsMatch(String testName, String a, String b) {
  if (a.trim().isEmpty || b.trim().isEmpty) return false;
  if (compactLabUnit(a) == compactLabUnit(b)) return true;
  final converted = convertLabValue(
    testName: testName,
    value: 100,
    fromUnit: a,
    toUnit: b,
  );
  return converted != null && (converted - 100).abs() < 0.05;
}

/// Classifies one extracted field.
///
/// [displayedUnitWasConverted] stays yellow for a successful unit conversion
/// so the user still confirms the normalized number (see demo knobs above).
ScanFieldAssessment assessScanField({
  required ExtractedField field,
  required String testName,
  required double? value,
  required String unit,
  required List<MedicalReport> priorReports,
  bool displayedUnitWasConverted = false,
}) {
  final name = testName.trim().isEmpty
      ? (field.testNameStd ?? field.testNameRaw).trim()
      : testName.trim();
  final prior = latestPriorReading(priorReports, testName: name);
  final definition = labDefinitionFor(name);

  if (name.isEmpty || value == null || !value.isFinite) {
    return ScanFieldAssessment(
      tier: ScanFieldTier.gray,
      priorValue: prior?.value,
      priorUnit: prior?.unit,
      priorDate: prior?.date,
    );
  }

  final targetUnit = prior?.unit ?? trendUnitFor(name);
  double? normalizedValue;
  String? normalizedUnit;
  if (targetUnit != null &&
      unit.trim().isNotEmpty &&
      !unitsMatch(name, unit, targetUnit)) {
    final converted = convertLabValue(
      testName: name,
      value: value,
      fromUnit: unit,
      toUnit: targetUnit,
    );
    if (converted != null) {
      normalizedValue = converted;
      normalizedUnit = targetUnit;
    }
  }

  final pendingConversion =
      normalizedValue != null && !displayedUnitWasConverted;
  final comparable = displayedUnitWasConverted
      ? value
      : (normalizedValue ?? value);
  final comparableUnit = displayedUnitWasConverted
      ? unit
      : (normalizedUnit ?? unit);
  // A successful conversion still needs a tap. See kScanAutoVerifyConfidence.
  final unitMismatch =
      displayedUnitWasConverted ||
      pendingConversion ||
      (prior != null &&
          !unitsMatch(
            name,
            comparableUnit.isEmpty ? unit : comparableUnit,
            prior.unit,
          )) ||
      (prior == null &&
          definition != null &&
          comparableUnit.trim().isNotEmpty &&
          !definition.isUnitMatch(comparableUnit) &&
          normalizedValue == null);

  final lowConfidence =
      !field.confidence.isFinite ||
      field.confidence < kScanAutoVerifyConfidence;
  final decimalProblem = _isDecimalOrOutlier(
    value: comparable,
    baseline: prior == null
        ? null
        : _baselineInUnit(testName: name, prior: prior, unit: comparableUnit),
    definition: definition,
  );

  final ScanFlagReason? reason;
  if (decimalProblem) {
    reason = ScanFlagReason.checkDecimal;
  } else if (unitMismatch) {
    reason = ScanFlagReason.unitMismatch;
  } else if (lowConfidence) {
    reason = ScanFlagReason.lowConfidence;
  } else if (comparableUnit.trim().isEmpty) {
    reason = ScanFlagReason.unitMismatch;
  } else {
    reason = null;
  }

  return ScanFieldAssessment(
    tier: reason == null ? ScanFieldTier.green : ScanFieldTier.yellow,
    reason: reason,
    priorValue: prior?.value,
    priorUnit: prior?.unit,
    priorDate: prior?.date,
    normalizedValue: normalizedValue,
    normalizedUnit: normalizedUnit,
  );
}

bool _isDecimalOrOutlier({
  required double value,
  required double? baseline,
  required LabTestDefinition? definition,
}) {
  final outside = definition != null && !definition.isPlausible(value);
  for (final factor in const [10.0, 100.0]) {
    final scaled = value / factor;
    final nearerBaseline =
        baseline != null &&
        baseline.abs() > 0.0001 &&
        (scaled - baseline).abs() <= (value - baseline).abs() &&
        (scaled - baseline).abs() / baseline.abs() <= 0.5;
    final scaledPlausible =
        definition != null && definition.isPlausible(scaled);
    if (nearerBaseline || (outside && scaledPlausible)) return true;
  }

  if (baseline != null && baseline.abs() > 0.0001) {
    final ratio = value.abs() / baseline.abs();
    if (ratio >= kScanOutlierJumpMultiple ||
        ratio <= 1 / kScanOutlierJumpMultiple) {
      return true;
    }
  }

  return outside;
}

double? _baselineInUnit({
  required String testName,
  required PriorLabReading prior,
  required String unit,
}) {
  if (unit.trim().isEmpty || unitsMatch(testName, prior.unit, unit)) {
    return prior.value;
  }
  return convertLabValue(
    testName: testName,
    value: prior.value,
    fromUnit: prior.unit,
    toUnit: unit,
  );
}

bool isSignificantTrendDelta({
  required String testName,
  required double previous,
  required double current,
}) {
  if (!previous.isFinite || !current.isFinite) return false;
  final baseline = previous.abs() < 0.0001 ? 0.0001 : previous.abs();
  final relative = (current - previous).abs() / baseline;
  if (relative >= kSignificantTrendDelta) return true;
  if ((current / previous).abs() >= kScanOutlierJumpMultiple) return true;

  final definition = labDefinitionFor(testName);
  if (definition == null) return false;
  final bounds = _typicalBounds(definition);
  if (bounds == null) return false;
  final previousInside = previous >= bounds.$1 && previous <= bounds.$2;
  final currentInside = current >= bounds.$1 && current <= bounds.$2;
  return previousInside != currentInside;
}

(double, double)? _typicalBounds(LabTestDefinition definition) {
  final match = RegExp(r'(\d+(?:\.\d+)?)\s*(?:-|–|—|to)\s*(\d+(?:\.\d+)?)')
      .firstMatch(definition.typicalRange);
  if (match == null) return null;
  final low = double.tryParse(match.group(1)!);
  final high = double.tryParse(match.group(2)!);
  if (low == null || high == null) return null;
  return (low, high);
}

String formatLabNumber(double value) {
  if (!value.isFinite) return '';
  if ((value - value.roundToDouble()).abs() < 1e-9) {
    return value.round().toString();
  }
  var text = value.toStringAsFixed(2);
  text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return text;
}

double? _toBase(String testName, String compactUnit, double value) {
  final scales = _scalesFor(testName);
  if (scales == null) return null;
  final factor = scales[compactUnit];
  if (factor == null) return null;
  if (factor is _Identity) return value;
  if (factor is _Multiply) return value * factor.factor;
  if (factor is _HbA1cToPercent) return (value / 10.929) + 2.15;
  return null;
}

double? _fromBase(String testName, String compactUnit, double base) {
  final scales = _scalesFor(testName);
  if (scales == null) return null;
  final factor = scales[compactUnit];
  if (factor == null) return null;
  if (factor is _Identity) return base;
  if (factor is _Multiply) {
    if (factor.factor == 0) return null;
    return base / factor.factor;
  }
  if (factor is _HbA1cToPercent) return (base - 2.15) * 10.929;
  return null;
}

/// Value → base unit. [_Multiply.factor] converts the printed unit into the base.
Map<String, Object>? _scalesFor(String testName) {
  switch (testName.trim().toLowerCase()) {
    case 'hemoglobin':
      return {
        'g/dl': const _Identity(),
        'gm/dl': const _Identity(),
        'g/l': const _Multiply(0.1),
      };
    case 'fasting blood sugar':
      return {'mg/dl': const _Identity(), 'mmol/l': const _Multiply(18.0182)};
    case 'hba1c':
      return {
        '%': const _Identity(),
        'percent': const _Identity(),
        'mmol/mol': const _HbA1cToPercent(),
      };
    case 'fasting insulin':
      return {
        'uiu/ml': const _Identity(),
        'µiu/ml': const _Identity(),
        'miu/l': const _Identity(),
        'mu/l': const _Identity(),
        'pmol/l': const _Multiply(1 / 6.945),
      };
    case 'tsh':
      return {
        'uiu/ml': const _Identity(),
        'miu/l': const _Identity(),
        'uiu/ml.': const _Identity(),
      };
    case 'lh':
    case 'fsh':
      return {
        'miu/ml': const _Identity(),
        'iu/l': const _Identity(),
        'u/l': const _Identity(),
      };
    case 'prolactin':
      return {
        'ng/ml': const _Identity(),
        'ug/l': const _Identity(),
        'µg/l': const _Identity(),
        'miu/l': const _Multiply(1 / 21.2),
      };
    case 'amh':
      return {'ng/ml': const _Identity(), 'pmol/l': const _Multiply(1 / 7.14)};
    case 'serum testosterone':
      return {'ng/dl': const _Identity(), 'nmol/l': const _Multiply(28.84)};
    default:
      return null;
  }
}

class _Identity {
  const _Identity();
}

class _Multiply {
  const _Multiply(this.factor);
  final double factor;
}

class _HbA1cToPercent {
  const _HbA1cToPercent();
}
