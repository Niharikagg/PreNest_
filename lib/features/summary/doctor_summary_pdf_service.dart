import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'clinical_summary_builder.dart';
import 'doctor_summary_provider.dart';

class DoctorSummaryPdfService {
  const DoctorSummaryPdfService();

  static const PdfColor _tealPrimary = PdfColor.fromInt(0xFF0F766E);
  static const PdfColor _tealDark = PdfColor.fromInt(0xFF115E59);
  static const PdfColor _tealLight = PdfColor.fromInt(0xFFCCFBF1);
  static const PdfColor _roseAccent = PdfColor.fromInt(0xFFE11D48);
  static const PdfColor _textDark = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _textMuted = PdfColor.fromInt(0xFF64748B);
  static const PdfColor _borderLight = PdfColor.fromInt(0xFFCBD5E1);
  static const PdfColor _bgSlate = PdfColor.fromInt(0xFFF8FAFC);
  static const PdfColor _amberDark = PdfColor.fromInt(0xFFB45309);
  static const PdfColor _amberBg = PdfColor.fromInt(0xFFFEF3C7);
  static const PdfColor _amberBorder = PdfColor.fromInt(0xFFFDE68A);

  /// Generates a single-page A4 doctor summary with symptom and lab rollups.
  Future<Uint8List> buildOnePagePdf(DoctorSummaryData data) async {
    final pdf = pw.Document();

    final fontBase = pw.Font.helvetica();
    final fontBold = pw.Font.helveticaBold();
    final fontOblique = pw.Font.helveticaOblique();

    final theme = pw.ThemeData.withFont(
      base: fontBase,
      bold: fontBold,
      italic: fontOblique,
    );

    // Limit items for guaranteed single-page A4 fit
    final displayedLabs = data.measuredLabs.take(5).toList();
    final displayedVitals = data.measuredVitals.take(2).toList();
    final displayedObservations = data.appObservations.take(3).toList();
    final displayedUncertain = data.uncertainItems.take(2).toList();
    final displayedQuestions = data.allQuestions.take(4).toList();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        theme: theme,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // 1. TOP HEADER & PATIENT META
              _buildHeader(data),
              pw.SizedBox(height: 5),

              // 2. CLINICAL SAFETY ALERT (NON-DIAGNOSTIC NOTICE)
              _buildSafetyDisclaimerBanner(),
              pw.SizedBox(height: 6),

              // 3. SECTION 1: MEASURED LAB & VITALS FACTS
              _buildSectionTitle(
                '1. Measured Lab & Vitals Facts (Verified Records)',
              ),
              pw.SizedBox(height: 3),
              _buildLabVitalsTable(displayedLabs, displayedVitals),
              pw.SizedBox(height: 6),

              // Sections 2 and 3 share a row; the daily rollup is grouped with
              // the cycle summary instead of interrupting Section 1.
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Left: 6-Month Cycle & PCOD/PCOS Summary
                  pw.Expanded(
                    flex: 1,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        _buildSectionTitle('2. Cycle, Symptoms & Lab Trends'),
                        pw.SizedBox(height: 3),
                        _buildCycleSummaryCard(data.cycleSummary),
                        pw.SizedBox(height: 4),
                        _buildClinicalRollup(data.clinicalSummary),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 8),
                  // Right: App Observations (Non-Diagnostic)
                  pw.Expanded(
                    flex: 1,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        _buildSectionTitle(
                          '3. App Observations (Non-Diagnostic)',
                        ),
                        pw.SizedBox(height: 3),
                        _buildObservationsCard(displayedObservations),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 6),

              if (displayedUncertain.isNotEmpty) ...[
                _buildSectionTitle(
                  '4. Uncertain / Needs-Review Items (Verify Paper Lab Report)',
                ),
                pw.SizedBox(height: 3),
                _buildUncertainItemsCard(displayedUncertain),
                pw.SizedBox(height: 6),
              ],

              // Section 5 remains numbered consistently when Section 4 is hidden.
              _buildSectionTitle('5. Questions to Ask Your Doctor / Clinician'),
              pw.SizedBox(height: 3),
              _buildQuestionsCard(displayedQuestions),
              pw.SizedBox(height: 6),

              // Footer disclaimer
              _buildFooterDisclaimer(),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  // --- PDF COMPONENT BUILDERS ---

  pw.Widget _buildHeader(DoctorSummaryData data) {
    final patientDetails = <String>[
      if (data.partnerName.trim().isNotEmpty) data.partnerName.trim(),
      if (data.partnerRole.trim().isNotEmpty) data.partnerRole.trim(),
      if (data.partnerAge > 0) 'Age: ${data.partnerAge}',
      if (data.bloodGroup.trim().isNotEmpty)
        'Blood Group: ${data.bloodGroup.trim()}',
    ].join(' | ');
    final hasSyntheticDemo = data.measuredLabs.any(
      (lab) => lab.isSyntheticDemo,
    );

    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: _bgSlate,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _tealLight, width: 1.5),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                children: [
                  pw.Container(
                    width: 8,
                    height: 8,
                    decoration: const pw.BoxDecoration(
                      color: _tealPrimary,
                      shape: pw.BoxShape.circle,
                    ),
                  ),
                  pw.SizedBox(width: 5),
                  pw.Text(
                    _pdfSafeText('PreNest - One-Page Doctor Visit Summary'),
                    style: pw.TextStyle(
                      fontSize: 12.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _tealDark,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Confidential Clinical Discussion Aid - Prepared On-Device',
                style: const pw.TextStyle(fontSize: 7.5, color: _textMuted),
              ),
              if (hasSyntheticDemo)
                pw.Text(
                  'SYNTHETIC DEMO DATA',
                  style: const pw.TextStyle(fontSize: 6, color: _textMuted),
                ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                _pdfSafeText(
                  'Patient: ${patientDetails.isEmpty ? "Not provided" : patientDetails}',
                ),
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _textDark,
                ),
              ),
              pw.SizedBox(height: 1),
              pw.Text(
                _pdfSafeText(
                  'Stage: ${data.stageDisplayName} - Date: ${_formatDate(data.generatedAt)}',
                ),
                style: const pw.TextStyle(fontSize: 7.5, color: _textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildSafetyDisclaimerBanner() {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: pw.BoxDecoration(
        color: _amberBg,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _amberBorder, width: 0.8),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 1),
            decoration: pw.BoxDecoration(
              color: _amberDark,
              borderRadius: pw.BorderRadius.circular(2),
            ),
            child: pw.Text(
              'NON-DIAGNOSTIC AID',
              style: pw.TextStyle(
                fontSize: 6,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
          ),
          pw.SizedBox(width: 6),
          pw.Expanded(
            child: pw.Text(
              'This summary organizes user-entered records, vitals, and trends for discussion with a registered medical practitioner. '
              'PreNest does not diagnose medical conditions, prescribe drugs, or replace clinical consultations.',
              style: const pw.TextStyle(fontSize: 6.5, color: _amberDark),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildSectionTitle(String title) {
    return pw.Row(
      children: [
        pw.Container(
          width: 3,
          height: 9,
          decoration: pw.BoxDecoration(
            color: _tealPrimary,
            borderRadius: pw.BorderRadius.circular(1),
          ),
        ),
        pw.SizedBox(width: 4),
        pw.Text(
          _pdfSafeText(title),
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
            color: _tealDark,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildClinicalRollup(ClinicalSummary summary) {
    final symptoms = summary.topSymptoms
        .take(3)
        .map((item) => '${item.title} (${item.count}d)')
        .join(', ');
    final flags = summary.worseOrRedFlagDates.take(3).join(', ');
    final deltas = summary.labDeltas
        .take(2)
        .map(
          (item) =>
              '${item.testName}: ${item.previousValue} ${item.previousUnit} to '
              '${item.latestValue} ${item.latestUnit}'
              '${item.isOutsideRange ? ' (outside available range)' : ''}',
        )
        .join('; ');
    final markers = summary.outOfRangeMarkers.take(2).join('; ');
    final lines = [
      '30-day symptoms: ${summary.totalLoggedDays} days; good ${summary.goodDays}, '
          'medium ${summary.mediumDays}, worse ${summary.worseDays}.',
      if (symptoms.isNotEmpty) 'Recurring: $symptoms.',
      if (flags.isNotEmpty) 'Worse/red-flag dates: $flags.',
      if (deltas.isNotEmpty) 'Latest lab comparisons: $deltas.',
      if (markers.isNotEmpty) 'Out-of-range markers: $markers.',
      'Partner sharing: ${summary.shareWithPartner ? "opted in" : "off by default"}.',
    ];
    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: _tealLight,
        border: pw.Border.all(color: _borderLight, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            '30-Day Symptoms and Lab Trends',
            style: pw.TextStyle(
              fontSize: 7.2,
              fontWeight: pw.FontWeight.bold,
              color: _tealDark,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            _pdfSafeText(lines.join(' ')),
            style: const pw.TextStyle(fontSize: 7.2, lineSpacing: 1.0),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildLabVitalsTable(
    List<LabFactItem> labs,
    List<VitalFactItem> vitals,
  ) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _borderLight, width: 0.8),
      ),
      child: pw.Table(
        border: pw.TableBorder.symmetric(
          inside: const pw.BorderSide(color: _borderLight, width: 0.5),
        ),
        columnWidths: const {
          0: pw.FlexColumnWidth(2.2),
          1: pw.FlexColumnWidth(1.4),
          2: pw.FlexColumnWidth(1.2),
          3: pw.FlexColumnWidth(2.0),
          4: pw.FlexColumnWidth(1.4),
        },
        children: [
          // Table Header
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: _bgSlate),
            children: [
              _buildTableHeaderCell('Test / Vital Parameter'),
              _buildTableHeaderCell('Recorded Value'),
              _buildTableHeaderCell('Date'),
              _buildTableHeaderCell('Printed Lab Reference Range'),
              _buildTableHeaderCell('Status / Verification'),
            ],
          ),
          // Labs Rows
          ...labs.map((lab) {
            return pw.TableRow(
              children: [
                _buildTableCell(lab.testName, isBold: true),
                _buildTableCell(
                  lab.valueWithUnit,
                  textColor: lab.isFlagged ? _roseAccent : _textDark,
                  isBold: lab.isFlagged,
                ),
                _buildTableCell(lab.dateStr),
                _buildTableCell(lab.referenceRange),
                _buildTableCell(
                  lab.statusLabel,
                  textColor: lab.isFlagged ? _amberDark : _tealPrimary,
                ),
              ],
            );
          }),
          // Vitals Rows
          ...vitals.map((v) {
            return pw.TableRow(
              children: [
                _buildTableCell('Vital: ${v.label}', isBold: true),
                _buildTableCell(v.value, isBold: true),
                _buildTableCell(v.dateStr),
                _buildTableCell('Clinical baseline guideline'),
                _buildTableCell(v.category, textColor: _tealPrimary),
              ],
            );
          }),
        ],
      ),
    );
  }

  pw.Widget _buildTableHeaderCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      child: pw.Text(
        _pdfSafeText(text),
        style: pw.TextStyle(
          fontSize: 6.8,
          fontWeight: pw.FontWeight.bold,
          color: _tealDark,
        ),
      ),
    );
  }

  pw.Widget _buildTableCell(
    String text, {
    bool isBold = false,
    PdfColor? textColor,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2.5),
      child: pw.Text(
        _pdfSafeText(text),
        maxLines: 1,
        overflow: pw.TextOverflow.clip,
        style: pw.TextStyle(
          fontSize: 6.8,
          fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: textColor ?? _textDark,
        ),
      ),
    );
  }

  pw.Widget _buildCycleSummaryCard(CycleSummaryData cycle) {
    final modeLabel = cycle.irregularCycleMode
        ? 'Irregular / Flexible Mode (PCOD/PCOS)'
        : 'Regular Window (~${cycle.averageCycleLength} days)';

    final symptomsStr = cycle.activeSymptoms.isEmpty
        ? 'No acute symptoms reported this cycle'
        : cycle.activeSymptoms.join(', ');

    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _borderLight, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _buildCompactPair('Tracking Mode:', modeLabel, isBoldValue: true),
          _buildCompactPair(
            'Cycle Status:',
            'Day ${cycle.currentCycleDay} • Last Period: ${cycle.lastPeriodDateStr} • Flow: ${cycle.flowIntensity}',
          ),
          _buildCompactPair('Top Symptoms:', symptomsStr),
          _buildCompactPair(
            'PCOS Self-Check:',
            '${cycle.flaggedPcosCount} of ${cycle.totalPcosCount} indicators noted',
            textColor: cycle.flaggedPcosCount > 0 ? _roseAccent : _tealPrimary,
          ),
          if (cycle.flaggedPcosNames.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 1.5),
              child: pw.Text(
                _pdfSafeText(
                  'Flagged: ${cycle.flaggedPcosNames.take(3).join("; ")}',
                ),
                style: const pw.TextStyle(fontSize: 6.2, color: _textMuted),
              ),
            ),
        ],
      ),
    );
  }

  pw.Widget _buildObservationsCard(List<AppObservationItem> observations) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _borderLight, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: observations.map((obs) {
          return pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2.5),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  margin: const pw.EdgeInsets.only(top: 2, right: 3),
                  width: 3,
                  height: 3,
                  decoration: pw.BoxDecoration(
                    color: obs.isAttentionNeeded ? _roseAccent : _tealPrimary,
                    shape: pw.BoxShape.circle,
                  ),
                ),
                pw.Expanded(
                  child: pw.RichText(
                    text: pw.TextSpan(
                      children: [
                        pw.TextSpan(
                          text: _pdfSafeText('${obs.title}: '),
                          style: pw.TextStyle(
                            fontSize: 6.5,
                            fontWeight: pw.FontWeight.bold,
                            color: obs.isAttentionNeeded
                                ? _roseAccent
                                : _textDark,
                          ),
                        ),
                        pw.TextSpan(
                          text: _pdfSafeText(obs.detail),
                          style: const pw.TextStyle(
                            fontSize: 6.2,
                            color: _textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  pw.Widget _buildUncertainItemsCard(List<UncertainItem> items) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: _bgSlate,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _borderLight, width: 0.8),
      ),
      child: pw.Column(
        children: items.map((item) {
          return pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  '[Review] ',
                  style: pw.TextStyle(
                    fontSize: 6.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _amberDark,
                  ),
                ),
                pw.Text(
                  _pdfSafeText('${item.title}: '),
                  style: pw.TextStyle(
                    fontSize: 6.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _textDark,
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    _pdfSafeText('${item.reason} - ${item.recommendation}'),
                    style: const pw.TextStyle(fontSize: 6.2, color: _textMuted),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  pw.Widget _buildQuestionsCard(List<String> questions) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _tealLight, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: questions.asMap().entries.map((entry) {
          final idx = entry.key + 1;
          final q = entry.value;
          return pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2.5),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: 10,
                  child: pw.Text(
                    '$idx.',
                    style: pw.TextStyle(
                      fontSize: 6.8,
                      fontWeight: pw.FontWeight.bold,
                      color: _tealPrimary,
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    _pdfSafeText(q),
                    style: const pw.TextStyle(fontSize: 6.5, color: _textDark),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  pw.Widget _buildFooterDisclaimer() {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: pw.BoxDecoration(
        color: _bgSlate,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: _borderLight, width: 0.5),
      ),
      child: pw.Center(
        child: pw.Text(
          'Informational summary generated on-device by PreNest. Not a medical diagnosis or prescription. '
          'Please verify against original physical lab reports.',
          style: pw.TextStyle(
            fontSize: 6.2,
            fontStyle: pw.FontStyle.italic,
            color: _textMuted,
          ),
          textAlign: pw.TextAlign.center,
        ),
      ),
    );
  }

  pw.Widget _buildCompactPair(
    String label,
    String value, {
    bool isBoldValue = false,
    PdfColor? textColor,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 1.5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            _pdfSafeText('$label '),
            style: pw.TextStyle(
              fontSize: 6.5,
              fontWeight: pw.FontWeight.bold,
              color: _textMuted,
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              _pdfSafeText(value),
              style: pw.TextStyle(
                fontSize: 6.5,
                fontWeight: isBoldValue
                    ? pw.FontWeight.bold
                    : pw.FontWeight.normal,
                color: textColor ?? _textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime dt) {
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

  static String _pdfSafeText(String value) {
    final normalized = value
        .replaceAll('‐', '-')
        .replaceAll('‑', '-')
        .replaceAll('‒', '-')
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('−', '-')
        .replaceAll('•', '-')
        .replaceAll('·', '-')
        .replaceAll('→', '->')
        .replaceAll('↔', '<->')
        .replaceAll('∅', 'none')
        .replaceAll('☑', '[x]')
        .replaceAll('☐', '[ ]')
        .replaceAll(r'0\mathbb{d}', '0')
        .replaceAll(r'\mathbb{d}', '')
        .replaceAll(r'\mathbb', '')
        .replaceAll('µ', 'u')
        .replaceAll('μ', 'u')
        .replaceAll('≤', '<=')
        .replaceAll('≥', '>=')
        .replaceAll('≠', '!=')
        .replaceAll('≈', '~')
        .replaceAll('±', '+/-')
        .replaceAll('×', 'x')
        .replaceAll('°', ' deg')
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('…', '...');
    return String.fromCharCodes(
      normalized.runes.map((rune) {
        if (rune == 9 || rune == 10 || rune == 13) return rune;
        return rune >= 0x20 && rune <= 0x7e ? rune : 0x3f;
      }),
    );
  }

  /// Builds a clean plain-text formatted summary for quick copy or SMS/message sharing.
  String buildPlainTextSummary(DoctorSummaryData data) {
    final patientDetails = <String>[
      if (data.partnerName.trim().isNotEmpty) data.partnerName.trim(),
      if (data.partnerRole.trim().isNotEmpty) data.partnerRole.trim(),
      if (data.partnerAge > 0) 'Age: ${data.partnerAge}',
      if (data.bloodGroup.trim().isNotEmpty)
        'Blood Group: ${data.bloodGroup.trim()}',
    ].join(' | ');
    final hasSyntheticDemo = data.measuredLabs.any(
      (lab) => lab.isSyntheticDemo,
    );
    final buffer = StringBuffer();
    buffer.writeln('====================================');
    buffer.writeln('PreNest - One-Page Doctor Visit Summary');
    buffer.writeln('====================================');
    buffer.writeln(
      'Patient: ${patientDetails.isEmpty ? "Not provided" : patientDetails}',
    );
    buffer.writeln(
      'Stage / Mode: ${data.stageDisplayName} - ${data.stageDescription}',
    );
    if (hasSyntheticDemo) buffer.writeln('SYNTHETIC DEMO DATA');
    buffer.writeln('Generated: ${_formatDate(data.generatedAt)}');
    buffer.writeln(
      'Notice: Informational only. Not a medical diagnosis or prescription.',
    );
    buffer.writeln('');

    buffer.writeln('1. MEASURED LAB & VITALS FACTS:');
    for (final lab in data.measuredLabs) {
      buffer.writeln(
        '  - ${lab.testName}: ${lab.valueWithUnit} (Printed Ref: ${lab.referenceRange}) [${lab.dateStr}] - ${lab.statusLabel}',
      );
    }
    for (final vital in data.measuredVitals) {
      buffer.writeln(
        '  - ${vital.label}: ${vital.value} (${vital.category}) [${vital.dateStr}]',
      );
    }
    buffer.writeln('');

    buffer.writeln('2. CYCLE, DAILY SYMPTOMS & LAB TRENDS:');
    buffer.writeln(
      '  - Cycle mode: ${data.cycleSummary.irregularCycleMode ? "Irregular / Flexible Mode (PCOD/PCOS)" : "Regular Mode (~${data.cycleSummary.averageCycleLength} days)"}',
    );
    buffer.writeln(
      '  - Cycle status: Day ${data.cycleSummary.currentCycleDay}; last period ${data.cycleSummary.lastPeriodDateStr}; flow ${data.cycleSummary.flowIntensity}',
    );
    buffer.writeln(
      '  - Recent logged days: ${data.clinicalSummary.totalLoggedDays} '
      '(Good ${data.clinicalSummary.goodDays}, Medium ${data.clinicalSummary.mediumDays}, '
      'Worse ${data.clinicalSummary.worseDays})',
    );
    if (data.clinicalSummary.topSymptoms.isNotEmpty) {
      buffer.writeln(
        '  - Recurring symptoms: ${data.clinicalSummary.topSymptoms.map((item) => '${item.title} (${item.count} days)').join(', ')}',
      );
    }
    if (data.clinicalSummary.worseOrRedFlagDates.isNotEmpty) {
      buffer.writeln(
        '  - Worse / red-flag dates: ${data.clinicalSummary.worseOrRedFlagDates.join(', ')}',
      );
    }
    for (final delta in data.clinicalSummary.labDeltas) {
      buffer.writeln(
        '  - ${delta.testName}: ${delta.previousValue} ${delta.previousUnit} -> '
        '${delta.latestValue} ${delta.latestUnit}'
        '${delta.isSignificant ? ' (notable change)' : ''}'
        '${delta.isOutsideRange ? ' (outside available reference range)' : ''}',
      );
    }
    for (final marker in data.clinicalSummary.outOfRangeMarkers) {
      buffer.writeln('  - Out-of-range marker: $marker');
    }
    buffer.writeln(
      '  - Partner sharing: ${data.clinicalSummary.shareWithPartner ? "opted in" : "off by default"}.',
    );
    buffer.writeln(
      '  - Cycle symptoms: ${data.cycleSummary.activeSymptoms.isEmpty ? "None reported" : data.cycleSummary.activeSymptoms.join(", ")}',
    );
    buffer.writeln(
      '  - PCOS Self-Check: ${data.cycleSummary.flaggedPcosCount} of ${data.cycleSummary.totalPcosCount} indicators noted',
    );
    if (data.cycleSummary.flaggedPcosNames.isNotEmpty) {
      buffer.writeln(
        '    - Flagged signs: ${data.cycleSummary.flaggedPcosNames.join("; ")}',
      );
    }
    buffer.writeln('  - Pattern Note: ${data.cycleSummary.patternSummary}');
    buffer.writeln('');

    buffer.writeln('3. APP OBSERVATIONS (NON-DIAGNOSTIC):');
    for (final obs in data.appObservations) {
      buffer.writeln('  - [${obs.category}] ${obs.title}: ${obs.detail}');
    }
    buffer.writeln('');

    if (data.uncertainItems.isNotEmpty) {
      buffer.writeln('4. UNCERTAIN / NEEDS-REVIEW ITEMS:');
      for (final item in data.uncertainItems) {
        buffer.writeln(
          '  - ${item.title} (${item.confidencePercent}): ${item.reason} -> Recommendation: ${item.recommendation}',
        );
      }
      buffer.writeln('');
    }

    buffer.writeln('5. QUESTIONS TO ASK YOUR DOCTOR:');
    var qNum = 1;
    for (final q in data.allQuestions) {
      buffer.writeln('  $qNum. $q');
      qNum++;
    }
    buffer.writeln('');
    buffer.writeln('====================================');
    buffer.writeln(
      'Disclaimer: Informational summary generated on-device by PreNest. Not a medical diagnosis or prescription. Please verify against original lab reports.',
    );
    buffer.writeln('====================================');
    return _pdfSafeText(buffer.toString());
  }
}
