import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../core/contracts/extraction_service.dart';
import '../../../core/models/extracted_field.dart';
import 'parser.dart';

class MlKitExtractionService implements ExtractionService {
  const MlKitExtractionService({this.parser = const ReportParser()});

  final ReportParser parser;

  @override
  Future<List<ExtractedField>> extract(File image) async {
    if (!image.existsSync()) {
      throw const ReportExtractionException(
        'The selected report image is no longer available.',
      );
    }

    if (image.path.toLowerCase().endsWith('.txt')) {
      return parser.parsePlainText(
        await image.readAsString(),
        sourceConfidence: 0.95,
      );
    }

    TextRecognizer? textRecognizer;
    try {
      final inputImage = InputImage.fromFilePath(image.path);
      textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final recognizedText = await textRecognizer.processImage(inputImage);
      return parser.parseRecognizedText(recognizedText);
    } catch (error, stackTrace) {
      debugPrint(
        '[MlKitExtractionService] Text recognition failed: $error\n$stackTrace',
      );
      throw ReportExtractionException(
        'Text recognition failed. Please retry the scan. ($error)',
      );
    } finally {
      await textRecognizer?.close();
    }
  }
}

class ReportExtractionException implements Exception {
  const ReportExtractionException(this.message);

  final String message;

  @override
  String toString() => message;
}
