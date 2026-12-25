import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/providers.dart';
import 'app/router.dart';
import 'app/theme.dart';
import 'core/data/local_database_service.dart';
import 'core/data/session_database_service.dart';
import 'core/data/shared_preferences_app_metadata_store.dart';
import 'core/security/app_security_service.dart';
import 'core/security/flutter_secure_key_storage.dart';
import 'core/security/local_auth_biometric_authenticator.dart';
import 'features/demo/demo_report_seeder.dart';
import 'features/lock/app_lock_gate.dart';
import 'features/records/report_document_storage.dart';
import 'features/records/records_provider.dart';
import 'features/reports/capture/report_scan_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
          databaseServiceProvider.overrideWithValue(sessionDb),
          appMetadataStoreProvider.overrideWithValue(metadataStore),
          initialVerifiedResultsProvider.overrideWithValue(initialResults),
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
        databaseServiceProvider.overrideWithValue(persistentDatabase),
        initialVerifiedResultsProvider.overrideWithValue(initialResults),
      ],
      child: const MyApp(),
    ),
  );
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
