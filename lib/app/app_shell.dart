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
    final currentPath = GoRouterState.of(context).uri.path;
    final scannerActive = currentPath == '/scan';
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
      floatingActionButton: currentPath == '/verify'
          ? null
          : FloatingActionButton(
              mini: true,
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: Colors.white,
              tooltip: AppStrings.t('AI Advisor', currentLang),
              onPressed: () => context.push('/advisor'),
              child: const Icon(Icons.support_agent_rounded),
            ),
      bottomNavigationBar: Container(
        key: const ValueKey('app-bottom-navigation'),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 76,
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: _ShellNavItem(
                          label: AppStrings.t('Today', currentLang),
                          icon: Icons.today_outlined,
                          selectedIcon: Icons.today,
                          isSelected: currentIndex == 0,
                          onTap: () => navigationShell.goBranch(
                            0,
                            initialLocation: currentIndex == 0,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _ShellNavItem(
                          label: AppStrings.t('Care', currentLang),
                          icon: Icons.health_and_safety_outlined,
                          selectedIcon: Icons.health_and_safety,
                          isSelected: currentIndex == 1,
                          onTap: () => navigationShell.goBranch(
                            1,
                            initialLocation: currentIndex == 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 76,
                  child: _ScannerNavAction(
                    label: AppStrings.t('Scan', currentLang),
                    isSelected: scannerActive,
                    onTap: () => context.go('/scan'),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: _ShellNavItem(
                          label: AppStrings.t('Together', currentLang),
                          icon: Icons.people_outline,
                          selectedIcon: Icons.people,
                          isSelected: currentIndex == 2,
                          onTap: () => navigationShell.goBranch(
                            2,
                            initialLocation: currentIndex == 2,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _ShellNavItem(
                          label: AppStrings.t('Learn', currentLang),
                          icon: Icons.menu_book_outlined,
                          selectedIcon: Icons.menu_book,
                          isSelected: currentIndex == 3,
                          onTap: () => navigationShell.goBranch(
                            3,
                            initialLocation: currentIndex == 3,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _ShellNavItem(
                          label: AppStrings.t('Vault', currentLang),
                          icon: Icons.folder_open_outlined,
                          selectedIcon: Icons.folder_open,
                          isSelected: currentIndex == 4,
                          onTap: () => navigationShell.goBranch(
                            4,
                            initialLocation: currentIndex == 4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShellNavItem extends StatelessWidget {
  const _ShellNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isSelected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      key: ValueKey('shell-nav-item-${label.toLowerCase()}'),
      button: true,
      selected: isSelected,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 48,
              height: 30,
              decoration: BoxDecoration(
                color: isSelected
                    ? theme.colorScheme.secondaryContainer
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                isSelected ? selectedIcon : icon,
                size: 21,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10,
                color: color,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScannerNavAction extends StatelessWidget {
  const _ScannerNavAction({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      key: ValueKey('shell-nav-item-${label.toLowerCase()}'),
      button: true,
      selected: isSelected,
      label: label,
      child: Tooltip(
        message: label,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.translate(
              offset: const Offset(0, -9),
              child: Material(
                key: const ValueKey('scanner-nav-action'),
                color: theme.colorScheme.primary,
                elevation: isSelected ? 9 : 6,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: onTap,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: Icon(
                      Icons.document_scanner_outlined,
                      color: theme.colorScheme.onPrimary,
                      size: 27,
                    ),
                  ),
                ),
              ),
            ),
            Text(
              key: const ValueKey('scanner-nav-label'),
              label,
              maxLines: 1,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10,
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
