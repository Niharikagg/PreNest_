import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'contracts/database_service.dart';
import 'contracts/app_metadata_store.dart';
import 'data/local_database_service.dart';
import '../features/onboarding/mode_selection_state.dart';
import '../features/reports/extraction/mlkit_extractor.dart';
import '../features/reports/extraction/normaliser.dart';
import '../features/reports/extraction/parser.dart';
import '../features/stage/stage_provider.dart';
import '../mocks/mock_extraction_service.dart';
import 'contracts/extraction_service.dart';

final databaseServiceProvider = Provider<DatabaseService>((ref) {
  return LocalDatabaseService();
});

final appMetadataStoreProvider = Provider<AppMetadataStore>((ref) {
  final database = ref.watch(databaseServiceProvider);
  if (database is AppMetadataStore) return database as AppMetadataStore;
  throw StateError(
    'The configured persistence layer does not support app metadata.',
  );
});

/// Provider for clinical lab test dictionary matching and confidence scoring.
final normaliserProvider = Provider<LabNormaliser>((ref) {
  final stage = ref.watch(stageProvider);
  final activeMode = ref.watch(modeSelectionProvider).activeMode(stage);
  if (activeMode == PreNestMode.periodTracker) {
    return LabNormaliser.forPeriodMode();
  }
  return const LabNormaliser();
});

/// Provider for layout-aware parser of OCR blocks, rows, and candidate test values.
final reportParserProvider = Provider<ReportParser>((ref) {
  final stage = ref.watch(stageProvider);
  final activeMode = ref.watch(modeSelectionProvider).activeMode(stage);
  final normaliser = ref.watch(normaliserProvider);
  return ReportParser(
    normaliser: normaliser,
    restrictToDictionary: activeMode == PreNestMode.periodTracker,
  );
});

/// Production ML Kit extraction service with graceful fallback.
final mlKitExtractionServiceProvider = Provider<ExtractionService>((ref) {
  final parser = ref.watch(reportParserProvider);
  return MlKitExtractionService(parser: parser);
});

/// Mock extraction service provider.
final mockExtractionServiceProvider = Provider<ExtractionService>((ref) {
  return const MockExtractionService();
});

/// Notifier to toggle mock extraction mode if needed for testing or simulation.
class UseMockExtractionNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setUseMock(bool value) => state = value;
  void toggle() => state = !state;
}

final useMockExtractionProvider =
    NotifierProvider<UseMockExtractionNotifier, bool>(
      UseMockExtractionNotifier.new,
    );
