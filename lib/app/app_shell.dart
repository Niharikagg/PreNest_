import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n/app_l10n.dart';
import '../features/profile/profile_provider.dart';

class AppShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final couple = ref.watch(coupleProvider);
    final currentLang = ref.watch(languageProvider);
    final activePartner = couple.activePartner;
    final currentIndex = navigationShell.currentIndex;
    final theme = Theme.of(context);
    final activeName = activePartner.name.trim().isEmpty
        ? activePartner.role
        : activePartner.name.trim();
    final otherName = couple.otherPartner.name.trim().isEmpty
        ? couple.otherPartner.role
        : couple.otherPartner.name.trim();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'PreNest',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            Text(
              '$activeName & $otherName',
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        titleSpacing: 20,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: PopupMenuButton<AppLanguage>(
              icon: const Icon(Icons.translate, size: 20),
              tooltip: AppStrings.t('Language', currentLang),
              initialValue: currentLang,
              onSelected: (AppLanguage lang) {
                ref.read(languageProvider.notifier).setLanguage(lang);
              },
              itemBuilder: (context) => AppLanguage.values.map((lang) {
                final isSelected = lang == currentLang;
                return PopupMenuItem<AppLanguage>(
                  value: lang,
                  child: Row(
                    children: [
                      Icon(
                        isSelected ? Icons.check : Icons.circle_outlined,
                        size: 16,
                        color: isSelected
                            ? theme.colorScheme.primary
                            : Colors.transparent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        lang.label,
                        style: TextStyle(
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
      body: navigationShell,
      floatingActionButton: FloatingActionButton(
        mini: true,
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        tooltip: AppStrings.t('AI Advisor', currentLang),
        onPressed: () => context.push('/advisor'),
        child: const Icon(Icons.support_agent_rounded),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: (index) {
            navigationShell.goBranch(
              index,
              initialLocation: index == currentIndex,
            );
          },
          destinations: [
          NavigationDestination(
            icon: const Icon(Icons.today_outlined),
            selectedIcon: const Icon(Icons.today),
            label: AppStrings.t('Today', currentLang),
          ),
          NavigationDestination(
            icon: const Icon(Icons.health_and_safety_outlined),
            selectedIcon: const Icon(Icons.health_and_safety),
            label: AppStrings.t('Care', currentLang),
          ),
          NavigationDestination(
            icon: const Icon(Icons.people_outline),
            selectedIcon: const Icon(Icons.people),
            label: AppStrings.t('Together', currentLang),
          ),
          NavigationDestination(
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: const Icon(Icons.menu_book),
            label: AppStrings.t('Learn', currentLang),
          ),
          NavigationDestination(
            icon: const Icon(Icons.folder_open_outlined),
            selectedIcon: const Icon(Icons.folder_open),
            label: AppStrings.t('Vault', currentLang),
          ),
        ],
        ),
      ),
    );
  }
}
