part of '../timeline_screen.dart';

class _TimelineExploreSection extends StatelessWidget {
  const _TimelineExploreSection({required this.language});

  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: width,
              child: _exploreTile(
                context: context,
                title: AppStrings.t('Articles & Guides Library', language),
                subtitle: 'Indian nutrition, recovery, danger signs, PCOS & partner guides',
                icon: Icons.auto_stories_rounded,
                route: '/guides',
                badge: const Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: [
                    _SourceChip('WHO'),
                    _SourceChip('ICMR'),
                    _SourceChip('MoHFW'),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: width,
              child: _exploreTile(
                context: context,
                title: AppStrings.t('Symptom Checker', language),
                subtitle: 'Discomforts vs red flags',
                icon: Icons.health_and_safety_rounded,
                route: '/symptom-checker',
              ),
            ),
            SizedBox(
              width: width,
              child: _exploreTile(
                context: context,
                title: AppStrings.t('Media Vault', language),
                subtitle: 'Scans & Keepsakes',
                icon: Icons.photo_library_rounded,
                route: '/vault',
              ),
            ),
            SizedBox(
              width: width,
              child: _exploreTile(
                context: context,
                title: AppStrings.t('Privacy & Lock', language),
                subtitle: 'PIN & Offline Sync',
                icon: Icons.shield_outlined,
                route: '/privacy-sync',
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _exploreTile({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required String route,
    Widget? badge,
  }) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: InkWell(
        onTap: () => context.push(route),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: const Color(0xFF6D1D32)),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
              if (badge != null) ...[const SizedBox(height: 4), badge],
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
