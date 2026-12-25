part of '../timeline_screen.dart';

class _TimelineExploreSection extends StatelessWidget {
  const _TimelineExploreSection({required this.language});

  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 6,
        ),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFF3E8FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.shield_outlined,
            color: Color(0xFF7C3AED),
          ),
        ),
        title: Text(
          AppStrings.t('Privacy & Lock', language),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppTheme.textDark,
            fontSize: 14.5,
          ),
        ),
        subtitle: const Text(
          'PIN protection & offline vault sync',
          style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios_rounded,
          size: 14,
          color: Color(0xFF7C3AED),
        ),
        onTap: () => context.push('/privacy-sync'),
      ),
    );
  }
}

