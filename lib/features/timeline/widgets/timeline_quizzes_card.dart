part of '../timeline_screen.dart';

class _TimelineQuizzesCard extends StatelessWidget {
  const _TimelineQuizzesCard({
    required this.language,
    required this.partnerName,
    required this.activePartnerId,
    required this.pendingCount,
    required this.activeHint,
  });

  final AppLanguage language;
  final String partnerName;
  final String activePartnerId;
  final int pendingCount;
  final SmartPartnerHint? activeHint;

  @override
  Widget build(BuildContext context) {
    final activeHint = this.activeHint;
    final subtitle = pendingCount > 0
        ? 'Take a 1-min check-in • $pendingCount checkup & helping reminders pending'
        : 'Take a 1-min check-in to send $partnerName an effortless care hint.';
    return _timelineFlatCard(
      child: InkWell(
        onTap: () => context.push('/couple-quizzes'),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.volunteer_activism_rounded,
                  size: 20,
                  color: Color(0xFFE11D48),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppStrings.t('Couple Quizzes', language),
                    style: _timelineHeadingStyle(Theme.of(context)),
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: Color(0xFFE11D48),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
            ),
            if (activeHint != null) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDA4AF)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeHint.fromPartnerId == activePartnerId
                          ? 'Your Active Hint for $partnerName:'
                          : 'Gentle Hint from ${activeHint.fromPartnerName.trim().isEmpty ? 'Partner' : activeHint.fromPartnerName.trim()}:',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF881337),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      activeHint.hintText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF881337),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
