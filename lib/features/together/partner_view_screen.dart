import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/l10n/app_l10n.dart';
import '../profile/profile_provider.dart';
import '../security/partner_access_store.dart';

class PartnerViewScreen extends ConsumerWidget {
  const PartnerViewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final couple = ref.watch(coupleProvider);
    final partner = couple.activePartner;
    final granter = couple.primaryPartner;
    final viewer = couple.otherPartner;

    final isGrantor = partner.id == granter.id;
    final grantAsync = ref.watch(partnerAccessGrantProvider(viewer.id));

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              16,
              16,
              16,
              kBottomNavigationBarHeight + 56,
            ),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Partner Period Lab View',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppTheme.textDark,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Period lab summaries are shared only after an explicit grant from '
                '${granter.name.trim().isEmpty ? granter.role : granter.name.trim()}.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 16),
              if (isGrantor) ...[
                _GrantConsentCard(
                  couple: couple,
                  granter: granter,
                  viewer: viewer,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Use this screen to grant your partner access to your verified '
                  'period lab summary and supportive tasks. Access can be revoked anytime.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              ] else ...[
                grantAsync.when(
                  data: (grant) {
                    if (grant == null) {
                      return _LockedPartnerCard(
                        granter: granter,
                        viewer: viewer,
                      );
                    }
                    return _PartnerLabSummaryCard(
                      grant: grant,
                      granterId: granter.id,
                      language: AppLanguage.en,
                    );
                  },
                  loading: () => const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  error: (error, stackTrace) => _SectionCard(
                    child: Text(
                      'Unable to load partner access: $error',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GrantConsentCard extends ConsumerWidget {
  const _GrantConsentCard({
    required this.couple,
    required this.granter,
    required this.viewer,
  });

  final CoupleState couple;
  final PartnerProfile granter;
  final PartnerProfile viewer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.shield_outlined,
                color: AppTheme.primaryTeal,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Grant partner access to your period labs',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textDark,
                      ),
                    ),
                    Text(
                      'Your partner will see plain-language explanations and '
                      'supportive tasks for your verified period lab results.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: () => _grantAccess(ref, context, couple, viewer.id),
              icon: const Icon(Icons.person_add_rounded, size: 18),
              label: const Text('Grant Access'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _grantAccess(
    WidgetRef ref,
    BuildContext context,
    CoupleState couple,
    String partnerId,
  ) async {
    final store = ref.read(partnerAccessStoreProvider);
    await store.grantAccess(
      coupleId: couple.coupleId,
      granterId: couple.primaryPartner.id,
      partnerId: partnerId,
      grantedAt: DateTime.now(),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Partner access granted.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _LockedPartnerCard extends StatelessWidget {
  const _LockedPartnerCard({required this.granter, required this.viewer});

  final PartnerProfile granter;
  final PartnerProfile viewer;

  @override
  Widget build(BuildContext context) {
    final granterName = granter.name.trim().isEmpty
        ? granter.role
        : granter.name.trim();
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lock_outline,
                color: AppTheme.textMuted,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Access not granted by $granterName',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'You can view period lab summaries and tasks only after '
                      '$granterName grants explicit permission from their Partner View screen.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.request_page_rounded, size: 18),
              label: const Text('Request access'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PartnerLabSummaryCard extends ConsumerWidget {
  const _PartnerLabSummaryCard({
    required this.grant,
    required this.granterId,
    required this.language,
  });

  final PartnerAccessGrant grant;
  final String granterId;
  final AppLanguage language;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.person_outline,
                color: AppTheme.primaryTeal,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shared period lab summary',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textDark,
                      ),
                    ),
                    Text(
                      'Granted by ${grant.granterId} on ${_shortDate(grant.grantedAt)}.',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'What these results mean in plain language:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 8),
          _PlainExplanationItem(
            title: 'Hemoglobin',
            explanation: 'Carries oxygen in the blood. Low values may mean anemia or low iron; very high values need review too.',
            task: 'Encourage iron-rich foods and vitamin C with meals; remind her to bring the report to her doctor.',
          ),
          _PlainExplanationItem(
            title: 'TSH',
            explanation: 'Thyroid-stimulating hormone. Outside the printed range may affect periods, mood, and fertility.',
            task: 'Suggest a thyroid follow-up if flagged and help keep any prescribed medicine on schedule.',
          ),
          _PlainExplanationItem(
            title: 'Prolactin',
            explanation: 'A hormone that can affect menstrual cycles when outside the expected range.',
            task: 'Note any symptoms such as irregular periods and share them at the next visit.',
          ),
          _PlainExplanationItem(
            title: 'Verified result review',
            explanation: 'Only values you have confirmed or corrected in PreNest are shown here. OCR-extracted values are never treated as final.',
            task: 'Open the original scanned report in PreNest to verify any flagged value.',
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => ref
                  .read(partnerAccessStoreProvider)
                  .revokeAccess(
                    coupleId: grant.coupleId,
                    granterId: grant.granterId,
                    partnerId: grant.partnerId,
                  ),
              icon: const Icon(Icons.lock_outline, size: 18),
              label: const Text('Revoke Access'),
            ),
          ),
        ],
      ),
    );
  }

  String _shortDate(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

class _PlainExplanationItem extends StatelessWidget {
  const _PlainExplanationItem({
    required this.title,
    required this.explanation,
    required this.task,
  });

  final String title;
  final String explanation;
  final String task;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            explanation,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppTheme.textDark,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Suggested task: $task',
              style: const TextStyle(
                fontSize: 10.5,
                fontStyle: FontStyle.italic,
                color: AppTheme.textMuted,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: child,
    );
  }
}
