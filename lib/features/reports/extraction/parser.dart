import 'dart:math';
import 'dart:ui';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../core/models/extracted_field.dart';
import 'normaliser.dart';

/// Representation of an OCR line with text, optional bounding box, and confidence.
class OcrLineItem {
  final String text;
  final Rect? bbox;
  final double? confidence;

  const OcrLineItem({required this.text, this.bbox, this.confidence});
}

/// Layout-aware parser that transforms OCR blocks and text into standardized ExtractedFields.
class ReportParser {
  final LabNormaliser normaliser;
  final bool restrictToDictionary;

  const ReportParser({
    this.normaliser = const LabNormaliser(),
    this.restrictToDictionary = false,
  });

  /// Parse RecognizedText directly from Google ML Kit Text Recognition.
  List<ExtractedField> parseRecognizedText(RecognizedText recognizedText) {
    if (recognizedText.text.trim().isEmpty) {
      return const [];
    }

    final lineItems = <OcrLineItem>[];
    for (final block in recognizedText.blocks) {
      for (final line in block.lines) {
        if (line.text.trim().isNotEmpty) {
          lineItems.add(
            OcrLineItem(
              text: line.text.trim(),
              bbox: line.boundingBox,
              confidence: line.confidence,
            ),
          );
        }
      }
    }

    // Try parsing grouped OCR lines with bounding boxes
    final fields = parseOcrLineItems(lineItems);
    if (fields.isNotEmpty) {
      return fields;
    }

    // Fallback to plain text parsing
    return parsePlainText(recognizedText.text);
  }

  /// Parse a list of OCR line items by grouping them into horizontal rows using vertical proximity.
  List<ExtractedField> parseOcrLineItems(List<OcrLineItem> lineItems) {
    if (lineItems.isEmpty) return const [];

    // 1. Detect report date from line items
    final lines = lineItems.map((e) => e.text).toList();
    final reportDate = _extractReportDate(lines);
    final metadata = _extractPregnancyMetadata(lines);

    // 2. Group items into horizontal rows using Y coordinate proximity
    final groupedRows = _groupLinesIntoRows(lineItems);

    final extractedFields = <ExtractedField>[];
    int fieldCounter = 0;

    for (final row in groupedRows) {
      // Merge texts horizontally
      final rowText = row.items.map((e) => e.text).join(' ').trim();
      if (_isHeaderOrNoiseRow(rowText)) {
        continue;
      }

      final parsed = _parseCandidateRow(
        rowText,
        reportDate: reportDate,
        metadata: metadata,
        rowBbox: row.bbox,
        averageOcrConfidence: row.averageConfidence,
        idIndex: ++fieldCounter,
      );

      if (parsed != null) {
        extractedFields.add(parsed);
      }
    }

    return extractedFields;
  }

  /// Fallback parser for plain text, mock strings, or unboxed OCR output.
  List<ExtractedField> parsePlainText(
    String text, {
    DateTime? fallbackDate,
    Rect? fallbackBbox,
    double sourceConfidence = 0.85,
  }) {
    final rawLines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    if (rawLines.isEmpty) return const [];

    final reportDate = fallbackDate ?? _extractReportDate(rawLines);
    final metadata = _extractPregnancyMetadata(rawLines);
    final candidateLines = _combineColumnarTestRows(rawLines);
    final extractedFields = <ExtractedField>[];
    int fieldCounter = 0;

    for (final line in candidateLines) {
      if (_isHeaderOrNoiseRow(line)) {
        continue;
      }

      final parsed = _parseCandidateRow(
        line,
        reportDate: reportDate,
        metadata: metadata,
        rowBbox: fallbackBbox,
        averageOcrConfidence: sourceConfidence.isFinite
            ? sourceConfidence.clamp(0.0, 1.0).toDouble()
            : 0.85,
        idIndex: ++fieldCounter,
      );

      if (parsed != null) {
        extractedFields.add(parsed);
      }
    }

    return extractedFields;
  }

  /// Groups OCR line items whose vertical centers are close together.
  List<_RowCluster> _groupLinesIntoRows(List<OcrLineItem> items) {
    final validItems = items.where((i) => i.bbox != null).toList();
    if (validItems.isEmpty) {
      return items.map((i) => _RowCluster(items: [i], bbox: i.bbox)).toList();
    }

    // Sort by vertical position (top)
    validItems.sort((a, b) => a.bbox!.top.compareTo(b.bbox!.top));

    final clusters = <_RowCluster>[];

    for (final item in validItems) {
      final itemCenterY = item.bbox!.top + (item.bbox!.height / 2.0);
      bool merged = false;

      for (final cluster in clusters) {
        final clusterCenterY = cluster.bbox.top + (cluster.bbox.height / 2.0);
        final verticalTolerance = max(12.0, cluster.bbox.height * 0.65);

        if ((itemCenterY - clusterCenterY).abs() <= verticalTolerance) {
          cluster.add(item);
          merged = true;
          break;
        }
      }

      if (!merged) {
        clusters.add(_RowCluster(items: [item], bbox: item.bbox!));
      }
    }

    // Within each row, sort left-to-right
    for (final cluster in clusters) {
      cluster.items.sort((a, b) => a.bbox!.left.compareTo(b.bbox!.left));
    }

    return clusters;
  }

  List<String> _combineColumnarTestRows(List<String> lines) {
    final rows = <String>[];
    var index = 0;
    while (index < lines.length) {
      final label = lines[index];
      final match = normaliser.matchTest(label);
      if (match.score >= 0.9 &&
          index + 1 < lines.length &&
          RegExp(r'^\d+(?:\.\d+)?$').hasMatch(lines[index + 1])) {
        final cells = <String>[label, lines[index + 1]];
        var consumed = 2;
        if (index + 2 < lines.length && _looksLikeUnit(lines[index + 2])) {
          cells.add(lines[index + 2]);
          consumed++;
          if (index + 3 < lines.length &&
              RegExp(
                r'^(?:(?:\d+(?:\.\d+)?\s*(?:-|–|—|to)\s*\d+(?:\.\d+)?)|(?:<|>|<=|>=)\s*\d+(?:\.\d+)?)$',
              ).hasMatch(lines[index + 3])) {
            cells.add(lines[index + 3]);
            consumed++;
          }
        }
        rows.add(cells.join(' '));
        index += consumed;
      } else {
        rows.add(label);
        index++;
      }
    }
    return rows;
  }

  bool _looksLikeUnit(String text) =>
      text.contains('/') ||
      text.contains('%') ||
      text.contains('µ') ||
      text.contains('μ') ||
      text.contains('×') ||
      RegExp(r'^(?:mL|ml|g/d[lL]|gm/dl)$', caseSensitive: false).hasMatch(text);

  /// Check whether a line is a known report header, footer, or column title.
  bool _isHeaderOrNoiseRow(String text) {
    final lower = text.toLowerCase().trim();
    if (lower.isEmpty) return true;
    if (_parseDateFromText(text) != null) return true;

    const noiseKeywords = [
      'apex clinical',
      'diagnostics',
      'investigation observed',
      'observed unit',
      'reference range',
      'patient:',
      'patient name',
      'age/sex',
      'sample:',
      'lab director',
      'status: final',
      'wellness panel',
      'dr.',
      'page of',
      'report date',
      'collection date',
      'clinical context',
      'weeks +',
      'gestational age',
      'patient id',
      'accession id',
      'requesting unit',
      'report status',
      'important demonstration notice',
      'not a real medical report',
      'synthetic demo',
      'authorized',
      'clinical pathology',
    ];

    for (final keyword in noiseKeywords) {
      if (lower.contains(keyword)) {
        return true;
      }
    }

    // If row starts with 'Investigation' column label
    if (lower.startsWith('investigation') || lower.startsWith('test name')) {
      return true;
    }

    return false;
  }

  DateTime? _extractReportDate(List<String> lines) {
    final labels = ['report date', 'date of report', 'collection date'];
    for (final label in labels) {
      for (var index = 0; index < lines.length; index++) {
        final lower = lines[index].toLowerCase();
        final labelIndex = lower.indexOf(label);
        if (labelIndex < 0) continue;

        final sameLine = lines[index].substring(labelIndex + label.length);
        final date = _parseDateFromText(sameLine);
        if (date != null) return date;
        if (RegExp(r'\d').hasMatch(sameLine)) return null;
        if (index + 1 < lines.length) {
          return _parseDateFromText(lines[index + 1]);
        }
        return null;
      }
    }

    final dates = lines.map(_parseDateFromText).whereType<DateTime>().toSet();
    return dates.length == 1 ? dates.single : null;
  }

  DateTime? _parseDateFromText(String text) {
    final iso = RegExp(r'\b(20\d{2})-(\d{2})-(\d{2})\b').firstMatch(text);
    if (iso != null) {
      return _validDate(
        int.parse(iso.group(1)!),
        int.parse(iso.group(2)!),
        int.parse(iso.group(3)!),
      );
    }

    final dayFirst = RegExp(
      r'\b(\d{1,2})[-/.]([A-Za-z]{3,9}|\d{1,2})[-/.](20\d{2}|\d{2})\b',
    ).firstMatch(text);
    if (dayFirst != null) {
      final month = _parseMonth(dayFirst.group(2)!);
      final yearValue = int.parse(dayFirst.group(3)!);
      final year = yearValue < 100 ? 2000 + yearValue : yearValue;
      return _validDate(year, month, int.parse(dayFirst.group(1)!));
    }

    final monthFirst = RegExp(r'\b([A-Za-z]{3,9})\s+(\d{1,2}),?\s+(20\d{2})\b')
        .firstMatch(text);
    if (monthFirst != null) {
      return _validDate(
        int.parse(monthFirst.group(3)!),
        _parseMonth(monthFirst.group(1)!),
        int.parse(monthFirst.group(2)!),
      );
    }
    return null;
  }

  DateTime? _validDate(int year, int month, int day) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  int _parseMonth(String monthStr) {
    final number = int.tryParse(monthStr);
    if (number != null) return number;
    const months = [
      'jan',
      'feb',
      'mar',
      'apr',
      'may',
      'jun',
      'jul',
      'aug',
      'sep',
      'oct',
      'nov',
      'dec',
    ];
    final monthIndex = months.indexWhere(
      (month) => monthStr.toLowerCase().startsWith(month),
    );
    return monthIndex + 1;
  }

  ({String? stage, int? trimester, int? pregnancyWeek})
  _extractPregnancyMetadata(List<String> lines) {
    final text = lines.join(' ').toLowerCase();
    final trimesterMatch = RegExp(
      r'\b(first|1st|second|2nd|third|3rd)\s+trimester\b|\btrimester\s*(1|2|3|i{1,3})\b',
    ).firstMatch(text);
    int? trimester;
    if (trimesterMatch != null) {
      final ordinal = trimesterMatch.group(1)?.toLowerCase();
      final numeric = trimesterMatch.group(2)?.toLowerCase();
      trimester = switch (ordinal ?? numeric) {
        'first' || '1st' || '1' || 'i' => 1,
        'second' || '2nd' || '2' || 'ii' => 2,
        'third' || '3rd' || '3' || 'iii' => 3,
        _ => null,
      };
    }
    final weekMatch = RegExp(r'\b(\d{1,2})\s*(?:weeks?|wks?)\b')
        .firstMatch(text);
    final parsedWeek = int.tryParse(weekMatch?.group(1) ?? '');
    final pregnancyWeek =
        parsedWeek != null && parsedWeek >= 1 && parsedWeek <= 42
        ? parsedWeek
        : null;
    final stage = trimester != null || pregnancyWeek != null
        ? 'pregnancy'
        : null;
    return (stage: stage, trimester: trimester, pregnancyWeek: pregnancyWeek);
  }

  /// Parses a single candidate row line into an ExtractedField.
  ExtractedField? _parseCandidateRow(
    String rowText, {
    required DateTime? reportDate,
    required ({String? stage, int? trimester, int? pregnancyWeek}) metadata,
    required Rect? rowBbox,
    required double averageOcrConfidence,
    required int idIndex,
  }) {
    String remaining = rowText.trim();
    if (remaining.isEmpty) return null;

    // 1. Extract printed reference range if present
    String? printedRange;
    final rangeRegex = RegExp(
      r'(?:[\(\[]\s*)?(\d+(?:\.\d+)?\s*(?:-|–|—|to)\s*\d+(?:\.\d+)?)(?:\s*[\)\]])?',
    );
    final inequalityRangeRegex = RegExp(
      r'(?:[\(\[]\s*)?((?:<|>|<=|>=)\s*\d+(?:\.\d+)?)(?:\s*[\)\]])?',
    );

    final rangeMatch = rangeRegex.firstMatch(remaining);
    final ineqMatch = inequalityRangeRegex.firstMatch(remaining);

    if (rangeMatch != null) {
      printedRange = rangeMatch.group(1)?.trim();
      // Remove range from remaining string to prevent interference with observed value
      remaining = remaining.replaceRange(rangeMatch.start, rangeMatch.end, ' ');
    } else if (ineqMatch != null) {
      printedRange = ineqMatch.group(1)?.trim();
      remaining = remaining.replaceRange(ineqMatch.start, ineqMatch.end, ' ');
    }

    // Remove units before selecting numeric values so multipliers are not read as results.
    final unitMatch = _extractUnitMatch(remaining);
    final extractedUnit = unitMatch?.canonical;
    if (unitMatch != null) {
      remaining = remaining.replaceRange(unitMatch.start, unitMatch.end, ' ');
    }

    // 3. Extract observed numeric value
    double? extractedValue;
    final valueRegex = RegExp(r'\b(\d+(?:\.\d+)?)\b');
    final valMatches = valueRegex.allMatches(remaining).toList();

    if (valMatches.isNotEmpty) {
      // The observed value is typically the last remaining number
      final lastValMatch = valMatches.last;
      extractedValue = double.tryParse(lastValMatch.group(1) ?? '');
      if (extractedValue != null) {
        remaining = remaining.replaceRange(
          lastValMatch.start,
          lastValMatch.end,
          ' ',
        );
      }
    }

    // 4. Clean up remaining text to form testNameRaw
    final testNameRaw = remaining
        .replaceAll(RegExp(r'[:;,\|\-\_\.]+$'), '')
        .replaceAll(RegExp(r'^[:;,\|\-\_\.]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (testNameRaw.isEmpty || testNameRaw.length < 2) {
      return null;
    }

    // 5. Match with LabNormaliser
    final match = normaliser.matchTest(testNameRaw);

    if (extractedValue == null) {
      return null;
    }

    // Drop uncatalogued rows when restricted to the active mode dictionary.
    if (restrictToDictionary && match.definition == null) {
      return null;
    }

    // Unknown numeric rows need an explicit measurement unit to exclude metadata.
    if (match.definition == null && extractedUnit == null) {
      return null;
    }

    // Use standardized values from dictionary if available
    final canonicalName = match.canonicalName;
    final unit = extractedUnit;
    final finalPrintedRange = printedRange ?? match.definition?.typicalRange;

    // 6. Calculate transparent confidence score
    final confResult = normaliser.calculateConfidence(
      ocrConfidence: averageOcrConfidence,
      nameMatchScore: match.score,
      value: extractedValue,
      unit: unit,
      definition: match.definition,
    );

    return ExtractedField(
      id: 'field_${idIndex}_${DateTime.now().millisecondsSinceEpoch}',
      testNameRaw: testNameRaw,
      testNameStd: canonicalName ?? testNameRaw,
      value: extractedValue,
      unit: unit,
      date: reportDate,
      stage: metadata.stage,
      trimester: metadata.trimester,
      pregnancyWeek: metadata.pregnancyWeek,
      printedRange: finalPrintedRange,
      confidence: confResult.score,
      status: reportDate == null
          ? ExtractionStatus.needsReview
          : confResult.status,
      bbox: rowBbox,
    );
  }

  ({String canonical, int start, int end})? _extractUnitMatch(String text) {
    final gonadotropinUnit = RegExp(
      r'\bm(?:i|l|1)u\s*/\s*m[l1]\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (gonadotropinUnit != null) {
      return (
        canonical: 'mIU/mL',
        start: gonadotropinUnit.start,
        end: gonadotropinUnit.end,
      );
    }

    final thyroidUnit = RegExp(
      r'\b(?:u|µ|μ)(?:i|l)u\s*/\s*m[l1]\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (thyroidUnit != null) {
      return (
        canonical: 'uIU/mL',
        start: thyroidUnit.start,
        end: thyroidUnit.end,
      );
    }

    final cbcUnit = RegExp(
      r'(?<![\d.])(?:×|x|\uFFFD)?\s*10\s*(?:\^\s*3|³|3|\uFFFD)?\s*/\s*(?:µ|μ|u|mc|\uFFFD)?l?\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (cbcUnit != null) {
      return (canonical: '×10³/µL', start: cbcUnit.start, end: cbcUnit.end);
    }

    final units = <(String, String)>[
      (r'\bmillion\s*(?:/|per)\s*mL\b', 'million/mL'),
      (r'\b(?:gm|g)\s*/\s*dl\b', 'g/dL'),
      (r'\bmg\s*/\s*dl\b', 'mg/dL'),
      (r'\bmIU\s*/\s*mL\b', 'mIU/mL'),
      (r'\bmIU\s*/\s*L\b', 'mIU/L'),
      (r'\b(?:u|µ|μ)IU\s*/\s*mL\b', 'uIU/mL'),
      (r'\bng\s*/\s*dl\b', 'ng/dL'),
      (r'\bng\s*/\s*mL\b', 'ng/mL'),
      (r'\bpg\s*/\s*mL\b', 'pg/mL'),
      (r'\bmmol\s*/\s*L\b', 'mmol/L'),
      (r'\bµmol\s*/\s*L\b', 'µmol/L'),
      (r'\b(?:cells\s*/\s*mcL|lakh\s*/\s*cumm|k\s*/\s*uL)\b', 'cells/mcL'),
      (r'\bmm\s*/\s*hr\b', 'mm/hr'),
      (r'\bmm\s*hg\b', 'mmHg'),
      (r'\b(?:u|iu)\s*/\s*l\b', 'U/L'),
      (r'\bpmol\s*/\s*L\b', 'pmol/L'),
      (r'\bnmol\s*/\s*L\b', 'nmol/L'),
      (r'\bmL\b', 'mL'),
      (r'\bkg\b', 'kg'),
      (r'\blbs\b', 'lbs'),
      (r'%', '%'),
    ];
    for (final (pattern, canonical) in units) {
      final match = RegExp(pattern, caseSensitive: false).firstMatch(text);
      if (match != null) {
        return (canonical: canonical, start: match.start, end: match.end);
      }
    }
    return null;
  }
}

/// Helper container representing a horizontal row cluster of OCR items.
class _RowCluster {
  final List<OcrLineItem> items;
  Rect bbox;

  _RowCluster({required this.items, Rect? bbox})
    : bbox =
          bbox ??
          (items.isNotEmpty && items.first.bbox != null
              ? items.first.bbox!
              : Rect.zero);

  void add(OcrLineItem item) {
    items.add(item);
    if (item.bbox != null) {
      bbox = bbox.expandToInclude(item.bbox!);
    }
  }

  double get averageConfidence {
    final confs = items
        .map((e) => e.confidence)
        .whereType<double>()
        .where((confidence) => confidence.isFinite)
        .toList();
    if (confs.isEmpty) return 0.85;
    return confs.reduce((a, b) => a + b) / confs.length;
  }
}
