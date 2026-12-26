import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/contracts/extraction_service.dart';
import '../core/contracts/trend_service.dart';
import '../core/contracts/validity_engine.dart';
import '../core/di.dart';
import '../core/security/app_security_service.dart';
import '../core/security/flutter_secure_key_storage.dart';
import '../core/security/local_auth_biometric_authenticator.dart';
import '../features/reminders/local_reminder_service.dart';
import '../features/reports/capture/document_scanner_service.dart';
import '../features/records/report_document_storage.dart';
import '../features/security/name_alias_store.dart';
import '../features/security/partner_access_store.dart';
import '../features/trends/default_trend_service.dart';
import '../features/validity/default_validity_engine.dart';
import '../features/profile/profile_provider.dart';
import '../features/sync/supabase_storage_service.dart';

export '../core/di.dart';
export '../features/sync/couple_sync_repository.dart'
    show coupleSyncRepositoryProvider;

/// Provider for Riddhi's AppSecurityService.
final appSecurityServiceProvider = Provider<AppSecurityService>((ref) {
  final service = AppSecurityService(
    authenticator: LocalAuthBiometricAuthenticator(),
    secureStorage: FlutterSecureKeyStorage(),
  );
  ref.onDispose(service.dispose);
  return service;
});

/// Provider for clinical lab extraction service (ML Kit with graceful fallback).
final extractionServiceProvider = Provider<ExtractionService>((ref) {
  final useMock = ref.watch(useMockExtractionProvider);
  if (useMock) {
    return ref.watch(mockExtractionServiceProvider);
  }
  return ref.watch(mlKitExtractionServiceProvider);
});

/// Provider for Pooja's clinical lab validity engine.
final validityEngineProvider = Provider<ValidityEngine>((ref) {
  return const DefaultValidityEngine();
});

/// Provider for Pooja's trend service, backed by DefaultValidityEngine.
final trendServiceProvider = Provider<TrendService>((ref) {
  final validityEngine = ref.watch(validityEngineProvider);
  return DefaultTrendService(validityEngine: validityEngine);
});

/// Provider for session-scoped local reminders.
final localReminderServiceProvider = Provider<LocalReminderService>((ref) {
  return LocalReminderService();
});

/// Provider for Niharika's document scanner service.
final documentScannerServiceProvider = Provider<DocumentScannerService>((ref) {
  return const DocumentScannerService();
});

final reportDocumentStorageProvider = Provider<ReportDocumentStorage>((ref) {
  return const ReportDocumentStorage();
});

/// Optional private cloud storage helper for `lab-reports` and `media-vault`.
/// Safe no-op fallback when `SUPABASE_URL` / `SUPABASE_ANON_KEY` are unset.
final supabaseStorageServiceProvider = Provider<SupabaseStorageService>((ref) {
  return const SupabaseStorageService();
});

/// Persists user-confirmed test-name corrections for report verification.
final nameAliasStoreProvider = Provider<NameAliasStore>((ref) {
  final storage = FlutterSecureKeyStorage();
  return NameAliasStore(secureStorage: storage);
});

/// Persists explicit partner-access grants for period lab summaries/tasks.
final partnerAccessStoreProvider = Provider<PartnerAccessStore>((ref) {
  final storage = FlutterSecureKeyStorage();
  return PartnerAccessStore(secureStorage: storage);
});

/// Active grant from the primary partner (Her) to the secondary partner (Him)
/// for viewing period lab summaries and tasks.
final partnerAccessGrantProvider =
    FutureProvider.family<PartnerAccessGrant?, String>((ref, partnerId) async {
      final couple = ref.watch(coupleProvider);
      final store = ref.read(partnerAccessStoreProvider);
      return store.getGrant(
        coupleId: couple.coupleId,
        granterId: couple.primaryPartner.id,
        partnerId: partnerId,
      );
    });
