import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/providers.dart';
import 'app/router.dart';
import 'app/theme.dart';
import 'core/config/supabase_config.dart';
import 'core/data/local_database_service.dart';
import 'core/data/session_database_service.dart';
import 'core/data/shared_preferences_app_metadata_store.dart';
import 'core/security/app_security_service.dart';
import 'core/security/flutter_secure_key_storage.dart';
import 'core/security/local_auth_biometric_authenticator.dart';
import 'features/demo/demo_report_seeder.dart';
import 'features/lock/app_lock_gate.dart';
import 'features/onboarding/onboarding_persistence.dart';
import 'features/records/report_document_storage.dart';
import 'features/records/records_provider.dart';
import 'features/reports/capture/report_scan_storage.dart';
import 'features/sync/supabase_couple_sync_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final initialOnboardingCompleted =
      prefs.getBool(OnboardingPersistenceService.keyOnboardingCompleted) ??
      false;
  setOnboardingCompletedForRouter(initialOnboardingCompleted);

  final supabaseReady = await _initializeSupabaseIfConfigured();

  if (!kIsWeb) {
    await const ReportDocumentStorage().clearSessionDocuments();
    await const ReportScanStorage().clearSessionScans();
  }

  final platform = defaultTargetPlatform;
  final supportsSqlCipher =
      !kIsWeb &&
      (platform == TargetPlatform.android || platform == TargetPlatform.iOS);
  if (!supportsSqlCipher) {
    final sessionDb = SessionDatabaseService();
    const metadataStore = SharedPreferencesAppMetadataStore();
    await metadataStore.initialize();
    await DemoReportSeeder(sessionDb).seedPcosIfNeeded();
    final initialResults = await sessionDb.getAllVerifiedResults();
    runApp(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          databaseServiceProvider.overrideWithValue(sessionDb),
          appMetadataStoreProvider.overrideWithValue(metadataStore),
          initialVerifiedResultsProvider.overrideWithValue(initialResults),
          if (supabaseReady)
            coupleSyncRepositoryProvider.overrideWithValue(
              SupabaseCoupleSyncRepository(),
            ),
        ],
        child: const MyApp(),
      ),
    );
    return;
  }

  final persistentDatabase = LocalDatabaseService();
  await persistentDatabase.initialize();
  await DemoReportSeeder(persistentDatabase).seedPcosIfNeeded();
  final initialResults = await persistentDatabase.getAllVerifiedResults();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        databaseServiceProvider.overrideWithValue(persistentDatabase),
        initialVerifiedResultsProvider.overrideWithValue(initialResults),
        if (supabaseReady)
          coupleSyncRepositoryProvider.overrideWithValue(
            SupabaseCoupleSyncRepository(),
          ),
      ],
      child: const MyApp(),
    ),
  );
}

Future<bool> _initializeSupabaseIfConfigured() async {
  if (!SupabaseConfig.isConfigured) {
    debugPrint(
      'Supabase not configured (--dart-define SUPABASE_URL / SUPABASE_ANON_KEY missing). '
      'Running with local offline sync fallback.',
    );
    return false;
  }

  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      anonKey: SupabaseConfig.anonKey,
    );
    final auth = Supabase.instance.client.auth;
    if (auth.currentSession == null) {
      await auth.signInAnonymously();
    }
    return true;
  } catch (error) {
    debugPrint(
      'Supabase initialization failed ($error). Falling back to local offline sync.',
    );
    return false;
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.securityService});

  final AppSecurityService? securityService;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppSecurityService _securityService =
      widget.securityService ??
      AppSecurityService(
        authenticator: LocalAuthBiometricAuthenticator(),
        secureStorage: FlutterSecureKeyStorage(),
      );

  @override
  void dispose() {
    _securityService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        appSecurityServiceProvider.overrideWithValue(_securityService),
      ],
      child: MaterialApp.router(
        title: 'PreNest',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: appRouter,
        builder: (context, child) => AppLockGate(
          securityService: _securityService,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
