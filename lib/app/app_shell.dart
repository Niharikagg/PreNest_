import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n/app_l10n.dart';
import '../features/reminders/notifications_hub_provider.dart';

/// Material 3 4-tab navigation shell for PreNest:
/// Home (`/timeline`), Labs (`/labs`), Together (`/together`),
/// and Advisor (`/advisor`).
///
/// Top-left AppBar opens Reminders & Notifications (`/reminders`).
/// Top-right AppBar opens Profile (`/profile`).
class AppShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLang = ref.watch(languageProvider);
    final reminderCount = ref.watch(upcomingReminderBadgeCountProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final currentIndex = navigationShell.currentIndex;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colorScheme.surfaceContainerLow,
        leading: Padding(
          padding: const EdgeInsets.only(left: 4.0),
          child: IconButton(
            key: const ValueKey('app-bar-reminders-button'),
            tooltip: 'Reminders & Notifications',
            icon: Badge(
              isLabelVisible: reminderCount > 0,
              backgroundColor: colorScheme.primary,
              textColor: colorScheme.onPrimary,
              label: Text(reminderCount > 99 ? '99+' : '$reminderCount'),
              child: Icon(
                Icons.notifications_outlined,
                color: reminderCount > 0
                    ? colorScheme.primary
                    : colorScheme.onSurface,
              ),
            ),
            onPressed: () {
              if (reminderCount > 0) {
                SystemSound.play(SystemSoundType.alert);
                HapticFeedback.mediumImpact();
              }
              context.push('/reminders');
            },
          ),
        ),
        title: Text(
          'PreNest',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: colorScheme.onSurface,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: IconButton(
              key: const ValueKey('app-bar-profile-button'),
              tooltip: 'Profile',
              icon: Icon(Icons.person_outline, color: colorScheme.onSurface),
              onPressed: () => context.push('/profile'),
            ),
          ),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        key: const ValueKey('app-bottom-navigation'),
        selectedIndex: currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == currentIndex,
          );
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: const Icon(Icons.dashboard),
            label: AppStrings.t('Home', currentLang),
          ),
          NavigationDestination(
            icon: const Icon(Icons.biotech_outlined),
            selectedIcon: const Icon(Icons.biotech),
            label: AppStrings.t('Labs', currentLang),
          ),
          NavigationDestination(
            icon: const Icon(Icons.favorite_outline),
            selectedIcon: const Icon(Icons.favorite),
            label: AppStrings.t('Together', currentLang),
          ),
          NavigationDestination(
            icon: const Icon(Icons.auto_awesome_outlined),
            selectedIcon: const Icon(Icons.auto_awesome),
            label: AppStrings.t('Advisor', currentLang),
          ),
        ],
      ),
    );
  }
}
