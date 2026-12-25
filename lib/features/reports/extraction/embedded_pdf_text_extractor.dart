import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class EmbeddedPdfTextExtractor {
  const EmbeddedPdfTextExtractor();

  Future<String> extract(Uint8List pdfBytes) =>
      compute(_extractPdfText, pdfBytes);
}

String _extractPdfText(Uint8List pdfBytes) {
  final document = PdfDocument(inputBytes: pdfBytes);
  try {
    final lines = PdfTextExtractor(document).extractTextLines()
      ..sort((a, b) {
        final pageOrder = a.pageIndex.compareTo(b.pageIndex);
        return pageOrder == 0
            ? a.bounds.top.compareTo(b.bounds.top)
            : pageOrder;
      });
    return lines
        .map((line) {
          final words = line.wordCollection
            ..sort((a, b) => a.bounds.left.compareTo(b.bounds.left));
          final text = words
              .map((word) => word.text.trim())
              .where((word) => word.isNotEmpty)
              .join(' ');
          return text.isEmpty ? line.text : text;
        })
        .where((line) => line.trim().isNotEmpty)
        .join('\n');
  } finally {
    document.dispose();
  }
}
