import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../guides/guides_provider.dart';

class LearnScreen extends ConsumerWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const categories = [
      _GuideCategory(
        title: 'Period & PCOS',
        subtitle: 'PCOS and sustainable healthy habits',
        icon: Icons.calendar_month_rounded,
        color: AppTheme.primaryTeal,
        backgroundColor: AppTheme.primaryTealLight,
      ),
      _GuideCategory(
        title: 'Planning',
        subtitle: 'Preconception and folic acid guidance',
        icon: Icons.spa_outlined,
        color: AppTheme.warmRose,
        backgroundColor: AppTheme.warmRoseLight,
      ),
      _GuideCategory(
        title: 'Pregnancy',
        subtitle: 'Danger signs, ANC, nutrition and iron',
        icon: Icons.pregnant_woman_rounded,
        color: AppTheme.warmRose,
        backgroundColor: AppTheme.tintBlush,
      ),
      _GuideCategory(
        title: 'Postpartum',
        subtitle: 'Warning signs, recovery and emotional wellbeing',
        icon: Icons.favorite_outline_rounded,
        color: AppTheme.warmRoseDark,
        backgroundColor: AppTheme.tintBlush,
      ),
      _GuideCategory(
        title: 'Partner',
        subtitle: 'Labour support and male preconception',
        icon: Icons.people_outline_rounded,
        color: AppTheme.primaryTealDark,
        backgroundColor: AppTheme.primaryTealLight,
      ),
    ];

    void openCategory(String category) {
      final guides = ref.read(guidesProvider.notifier);
      guides
        ..setCategory(category)
        ..setSearchQuery('');
      context.push('/guides');
    }

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          16,
          16,
          16,
          kBottomNavigationBarHeight + 56,
        ),
        children: [
          const Text(
            'Explore by topic',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Essential and urgent guides appear first within each group.',
            style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 12),
          ...categories.map(
            (category) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: AppTheme.borderLight),
                ),
                child: ListTile(
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: category.backgroundColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(category.icon, color: category.color),
                  ),
                  title: Text(
                    category.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark,
                    ),
                  ),
                  subtitle: Text(category.subtitle),
                  trailing: Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: category.color,
                  ),
                  onTap: () => openCategory(category.title),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideCategory {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color backgroundColor;

  const _GuideCategory({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.backgroundColor,
  });
}
