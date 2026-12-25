import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/app/providers.dart';
import 'package:prenest/core/contracts/extraction_service.dart';
import 'package:prenest/core/models/extracted_field.dart';
import 'package:prenest/features/verify/verify_controller.dart';

void main() {
  test('ordinary verification starts without sample extraction data', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final state = container.read(verifyControllerProvider);

    expect(state.extractionOrigin, ExtractionOrigin.none);
    expect(state.fields, isEmpty);
    expect(state.canSave, isFalse);
  });

  test('internal sample extraction remains visibly non-saveable', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(verifyControllerProvider.notifier).loadSampleReport();

    final state = container.read(verifyControllerProvider);
    expect(state.extractionOrigin, ExtractionOrigin.sample);
    expect(state.fields, isNotEmpty);
    expect(state.canSave, isFalse);
  });

  test(
    'explicit mock extraction is marked as sample and cannot be saved',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(useMockExtractionProvider.notifier).setUseMock(true);

      await container
          .read(verifyControllerProvider.notifier)
          .extractFromImage(path: 'mock-report.png', bytes: Uint8List(0));

      final state = container.read(verifyControllerProvider);
      expect(state.extractionOrigin, ExtractionOrigin.sample);
      expect(state.statusMessage, contains('cannot be saved'));
      expect(state.canSave, isFalse);
    },
  );

  test(
    'empty extraction is an explicit failure, not a successful scan',
    () async {
      final container = ProviderContainer(
        overrides: [
          extractionServiceProvider.overrideWithValue(
            _FakeExtractionService(const []),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(verifyControllerProvider.notifier)
          .extractFromImage(path: 'empty-report.png', bytes: Uint8List(0));

      final state = container.read(verifyControllerProvider);
      expect(state.fields, isEmpty);
      expect(state.extractionOrigin, ExtractionOrigin.failed);
      expect(state.statusMessage, contains('No lab parameters'));
      expect(state.canSave, isFalse);
    },
  );

  test('OCR exceptions are surfaced without sample fallback', () async {
    final container = ProviderContainer(
      overrides: [
        extractionServiceProvider.overrideWithValue(
          _FakeExtractionService(
            const [],
            error: StateError('OCR platform failure'),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container
        .read(verifyControllerProvider.notifier)
        .extractFromImage(path: 'failed-report.png', bytes: Uint8List(0));

    final state = container.read(verifyControllerProvider);
    expect(state.fields, isEmpty);
    expect(state.extractionOrigin, ExtractionOrigin.failed);
    expect(state.statusMessage, contains('OCR platform failure'));
    expect(state.canSave, isFalse);
  });
}

class _FakeExtractionService implements ExtractionService {
  const _FakeExtractionService(this.fields, {this.error});

  final List<ExtractedField> fields;
  final Object? error;

  @override
  Future<List<ExtractedField>> extract(File image) async {
    if (error != null) throw error!;
    return fields;
  }
}
