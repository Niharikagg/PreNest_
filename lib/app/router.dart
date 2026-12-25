import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/advisor/chat_screen.dart';
import '../features/calendar/shared_calendar_screen.dart';
import '../features/care/care_screen.dart';
import '../features/couple/couple_quizzes_screen.dart';
import '../features/cycle/cycle_tracker_screen.dart';
import '../features/cycle/pcos_lab_panel_screen.dart';
import '../features/cycle/pcos_self_check_screen.dart';
import '../features/guides/guides_screen.dart';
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
import '../features/records/reports_screen.dart';
import '../features/records/records_screen.dart';
import '../features/records/test_detail_screen.dart';
import '../features/records/vitals_log_screen.dart';
import '../features/reports/capture/scan_screen.dart';
import '../features/reminders/medicine_reminders_screen.dart';
import '../features/security/privacy_sync_screen.dart';
import '../features/summary/doctor_summary_screen.dart';
import '../features/symptoms/symptom_checker_screen.dart';
import '../features/today/today_screen.dart';
import '../features/timeline/timeline_screen.dart';
import '../features/together/partner_view_screen.dart';
import '../features/together/together_screen.dart';
import '../features/trends/trends_screen.dart';
import '../features/validity/danger_sign_checker_screen.dart';
import '../features/vault/media_vault_screen.dart';
import '../features/vault/vault_screen.dart';
import '../features/verify/verify_controller.dart';
import '../features/verify/verify_screen.dart';
import 'app_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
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
              path: '/today',
              name: 'today',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: TodayScreen()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/care',
              name: 'care',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: CareScreen()),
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
              path: '/learn',
              name: 'learn',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: LearnScreen()),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/vault-home',
              name: 'vaultHome',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: VaultScreen()),
            ),
            GoRoute(
              path: '/scan',
              name: 'scan',
              pageBuilder: (context, state) => NoTransitionPage(
                child: ScanScreen(returnSelectionToCaller: state.extra == true),
              ),
            ),
            GoRoute(
              path: '/reports',
              name: 'reports',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: ReportsScreen()),
            ),
            GoRoute(
              path: '/records',
              name: 'records',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: RecordsScreen()),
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
              pageBuilder: (context, state) => NoTransitionPage(
                child: VerifyScreen(
                  initialDocument: state.extra is SelectedReportDocument
                      ? state.extra! as SelectedReportDocument
                      : null,
                ),
              ),
            ),
            GoRoute(
              path: '/trends',
              name: 'trends',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: TrendsScreen()),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/partner-view',
      name: 'partnerView',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: PartnerViewScreen()),
    ),
    GoRoute(
      path: '/timeline',
      name: 'timeline',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: TimelineScreen()),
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
      path: '/advisor',
      name: 'advisor',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const ChatScreen(),
    ),
    GoRoute(
      path: '/reminders',
      name: 'reminders',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const MedicineRemindersScreen(),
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
      path: '/vault',
      name: 'mediaVault',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const MediaVaultScreen(),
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
