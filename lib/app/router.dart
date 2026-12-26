import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/advisor/advisor_hub_screen.dart';
import '../features/calendar/shared_calendar_screen.dart';
import '../features/care/care_screen.dart';
import '../features/couple/couple_quizzes_screen.dart';
import '../features/cycle/cycle_tracker_screen.dart';
import '../features/cycle/pcos_lab_panel_screen.dart';
import '../features/cycle/pcos_self_check_screen.dart';
import '../features/guides/guides_screen.dart';
import '../features/labs/labs_hub_screen.dart';
import '../features/learn/learn_screen.dart';
import '../features/onboarding/entry_choice_screen.dart';
import '../features/onboarding/mode_select_screen.dart';
import '../features/onboarding/onboarding_finale_screen.dart';
import '../features/onboarding/onboarding_mcq_models.dart';
import '../features/onboarding/onboarding_mcq_screen.dart';
import '../features/onboarding/partner_onboarding_screen.dart';
import '../features/onboarding/planning_intake_screen.dart';
import '../features/onboarding/splash_intro_screen.dart';
import '../features/planning/planning_hub_screen.dart';
import '../features/postpartum/postpartum_screen.dart';
import '../features/pregnancy/anc_planner_screen.dart';
import '../features/pregnancy/birth_plan_screen.dart';
import '../features/pregnancy/contraction_timer_screen.dart';
import '../features/pregnancy/kick_counter_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/records/reports_screen.dart';
import '../features/records/records_screen.dart';
import '../features/records/test_detail_screen.dart';
import '../features/records/vitals_log_screen.dart';
import '../features/reports/capture/scan_screen.dart';
import '../features/reminders/notifications_hub_screen.dart';
import '../features/security/privacy_sync_screen.dart';
import '../features/summary/doctor_summary_screen.dart';
import '../features/symptoms/symptom_checker_screen.dart';
import '../features/today/today_screen.dart';
import '../features/timeline/timeline_screen.dart';
import '../features/together/partner_view_screen.dart';
import '../features/together/together_screen.dart';
import '../features/trends/trends_screen.dart';
import '../features/validity/danger_sign_checker_screen.dart';
import '../features/vault/vault_screen.dart';
import '../features/verify/verify_controller.dart';
import '../features/verify/verify_screen.dart';
import 'app_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

bool _onboardingCompletedCache = false;

/// Synchronously hydrated onboarding completion flag read by [appRouter]
/// before the first frame renders.
bool get isOnboardingCompletedCached => _onboardingCompletedCache;

/// Updates the router's cached onboarding completion flag.
void setOnboardingCompletedForRouter(bool value) {
  _onboardingCompletedCache = value;
}

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  redirect: (context, state) {
    final location = state.matchedLocation;
    if (location == '/splash' || location == '/') {
      return _onboardingCompletedCache ? '/timeline' : '/onboarding';
    }
    final isSetupPreview =
        kDebugMode && state.uri.queryParameters['preview'] == 'true';
    if (location == '/onboarding' &&
        _onboardingCompletedCache &&
        !isSetupPreview) {
      return '/timeline';
    }
    return null;
  },
  routes: [
    GoRoute(
      path: '/splash',
      name: 'splash',
      builder: (context, state) => const SplashIntroScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return AppShell(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/timeline',
              name: 'timeline',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: TimelineScreen()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/labs',
              name: 'labs',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: LabsHubScreen()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/together',
              name: 'together',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: TogetherScreen()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/advisor',
              name: 'advisor',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: AdvisorHubScreen()),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/profile',
      name: 'profile',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: '/today',
      name: 'today',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const TodayScreen(),
    ),
    GoRoute(
      path: '/care',
      name: 'care',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const CareScreen(),
    ),
    GoRoute(
      path: '/learn',
      name: 'learn',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const LearnScreen(),
    ),
    GoRoute(
      path: '/vault-home',
      name: 'vaultHome',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const VaultScreen(),
    ),
    GoRoute(
      path: '/scan',
      name: 'scan',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) =>
          ScanScreen(returnSelectionToCaller: state.extra == true),
    ),
    GoRoute(
      path: '/reports',
      name: 'reports',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const ReportsScreen(),
    ),
    GoRoute(
      path: '/records',
      name: 'records',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: const Text('Verified Records')),
        body: const RecordsScreen(),
      ),
      routes: [
        GoRoute(
          path: 'detail/:testName',
          name: 'testDetail',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (context, state) {
            final rawName = state.pathParameters['testName'] ?? '';
            final testName = Uri.decodeComponent(rawName);
            return TestDetailScreen(testName: testName);
          },
        ),
      ],
    ),
    GoRoute(
      path: '/verify',
      name: 'verify',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => Scaffold(
        body: VerifyScreen(
          initialDocument: state.extra is SelectedReportDocument
              ? state.extra! as SelectedReportDocument
              : null,
        ),
      ),
    ),
    GoRoute(
      path: '/trends',
      name: 'trends',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: const Text('Safe Trends')),
        body: const TrendsScreen(),
      ),
    ),
    GoRoute(
      path: '/partner-view',
      name: 'partnerView',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: PartnerViewScreen()),
    ),
    GoRoute(
      path: '/danger-signs',
      name: 'dangerSigns',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const DangerSignCheckerScreen(),
    ),
    GoRoute(
      path: '/calendar',
      name: 'calendar',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const SharedCalendarScreen(),
    ),
    GoRoute(
      path: '/symptom-checker',
      name: 'symptomChecker',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const SymptomCheckerScreen(),
    ),
    GoRoute(
      path: '/vitals',
      name: 'vitals',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const VitalsLogScreen(),
    ),
    GoRoute(
      path: '/reminders',
      name: 'reminders',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const NotificationsHubScreen(),
    ),
    GoRoute(
      path: '/couple-quizzes',
      name: 'coupleQuizzes',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const CoupleQuizzesScreen(),
    ),
    GoRoute(
      path: '/cycle',
      name: 'cycle',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const CycleTrackerScreen(),
    ),
    GoRoute(
      path: '/pcos-self-check',
      name: 'pcosSelfCheck',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const PcosSelfCheckScreen(),
    ),
    GoRoute(
      path: '/pcos-lab-panel',
      name: 'pcosLabPanel',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const PcosLabPanelScreen(),
    ),
    GoRoute(
      path: '/doctor-summary',
      name: 'doctorSummary',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const DoctorSummaryScreen(),
    ),
    GoRoute(
      path: '/planning',
      name: 'planning',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const PlanningHubScreen(),
    ),
    GoRoute(
      path: '/kick-counter',
      name: 'kickCounter',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const KickCounterScreen(),
    ),
    GoRoute(
      path: '/contraction-timer',
      name: 'contractionTimer',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const ContractionTimerScreen(),
    ),
    GoRoute(
      path: '/anc-planner',
      name: 'ancPlanner',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const AncPlannerScreen(),
    ),
    GoRoute(
      path: '/birth-plan',
      name: 'birthPlan',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const BirthPlanScreen(),
    ),
    GoRoute(
      path: '/postpartum',
      name: 'postpartum',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const PostpartumScreen(),
    ),
    GoRoute(
      path: '/guides',
      name: 'guides',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const GuidesScreen(),
    ),
    GoRoute(
      path: '/privacy-sync',
      name: 'privacySync',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const PrivacySyncScreen(),
    ),
    GoRoute(
      path: '/onboarding',
      name: 'onboarding',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const EntryChoiceScreen(),
      routes: [
        GoRoute(
          path: 'mode',
          name: 'onboardingMode',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (context, state) => const ModeSelectScreen(),
        ),
        GoRoute(
          path: 'partner-intake',
          name: 'partnerIntake',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (context, state) => const PartnerOnboardingScreen(),
        ),
        GoRoute(
          path: 'planning-intake',
          name: 'planningIntake',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (context, state) => const PlanningIntakeScreen(),
        ),
        GoRoute(
          path: 'mcq',
          name: 'onboardingMcq',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (context, state) => OnboardingMcqScreen(
            args: state.extra is OnboardingMcqArgs
                ? state.extra! as OnboardingMcqArgs
                : null,
            returnToQuery: state.uri.queryParameters['returnTo'],
          ),
        ),
        GoRoute(
          path: 'questions',
          name: 'onboardingQuestions',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (context, state) => OnboardingMcqScreen(
            args: state.extra is OnboardingMcqArgs
                ? state.extra! as OnboardingMcqArgs
                : null,
            returnToQuery: state.uri.queryParameters['returnTo'],
          ),
        ),
        GoRoute(
          path: 'finale',
          name: 'onboardingFinale',
          parentNavigatorKey: _rootNavigatorKey,
          builder: (context, state) => const OnboardingFinaleScreen(),
        ),
      ],
    ),
  ],
);
