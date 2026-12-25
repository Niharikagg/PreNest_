part of '../timeline_screen.dart';

class _TimelineLabTrendCard extends ConsumerWidget {
  const _TimelineLabTrendCard({
    required this.partner,
    required this.language,
    required this.accent,
    required this.theme,
  });

  final PartnerProfile partner;
  final AppLanguage language;
  final Color accent;
  final ThemeData theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(reportsByPersonProvider(partner.id));
    final parameters = trendParametersFor(partner, periodMode: true);

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.biotech_rounded,
                  size: 18,
                  color: AppTheme.primaryTeal,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lab Trends & Out-of-Range Flags',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textDark,
                        ),
                      ),
                      Text(
                        'Latest verified period-mode values versus printed ranges',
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
            reportsAsync.when(
              data: (reports) {
                if (parameters.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Column(
                  children: [
                    for (final parameter in parameters)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _TrendParameterRow(
                          parameter: parameter,
                          reports: reports,
                          personId: partner.id,
                          accent: accent,
                          theme: theme,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => context.push('/trends'),
                        child: const Text('View all trends'),
                      ),
                    ),
                  ],
                );
              },
              loading: () => const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              error: (error, stackTrace) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Unable to load lab trends: $error',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendParameterRow extends StatelessWidget {
  const _TrendParameterRow({
    required this.parameter,
    required this.reports,
    required this.personId,
    required this.accent,
    required this.theme,
  });

  final TrendParameter parameter;
  final List<MedicalReport> reports;
  final String personId;
  final Color accent;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final points = buildTrendPoints(
      reports: reports,
      personId: personId,
      parameter: parameter,
    );
    final available = points.where((point) => point.value != null).toList();
    final stats = summarizeTrend(available);
    final latest = available.isNotEmpty ? available.last : null;
    final range = ReferenceRange.parse(parameter.referenceRange);
    final latestValue = latest?.value;
    final isOutside =
        latestValue != null && range != null && !range.contains(latestValue);

    final valueText = latestValue?.toStringAsFixed(1) ?? '--';
    final dateText = latest != null
        ? '${latest.date.year}-${latest.date.month.toString().padLeft(2, '0')}-${latest.date.day.toString().padLeft(2, '0')}'
        : 'No data';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                parameter.label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textDark,
                ),
              ),
            ),
            if (isOutside)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.warmRose.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.warmRose),
                ),
                child: const Text(
                  'Outside range',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.warmRoseDark,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                '$valueText ${parameter.unit} • $dateText',
                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              ),
            ),
            if (stats.count > 1 && stats.difference != null)
              Text(
                '${stats.difference!.isNegative ? '' : '+'}${stats.difference!.toStringAsFixed(1)} ${parameter.unit}',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: stats.difference!.isNegative
                      ? AppTheme.warmRose
                      : accent,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 80,
          child: available.length < 2
              ? const Center(
                  child: Text(
                    'No trend yet',
                    style: TextStyle(fontSize: 10, color: AppTheme.textMuted),
                  ),
                )
              : RepaintBoundary(
                  child: CustomPaint(
                    size: Size(double.infinity, 80),
                    painter: _TrendSparklinePainter(
                      points: available,
                      accent: accent,
                      isOutside: isOutside,
                    ),
                  ),
                ),
        ),
        if (isOutside) ...[
          const SizedBox(height: 6),
          Text(
            '${parameter.label} is outside the printed range ${parameter.referenceRange}. '
            'This is a soft observation only—please discuss clinical correlation with your physician.',
            style: const TextStyle(
              fontSize: 10,
              color: AppTheme.warmRoseDark,
              height: 1.3,
            ),
          ),
        ],
      ],
    );
  }
}

class _TrendSparklinePainter extends CustomPainter {
  const _TrendSparklinePainter({
    required this.points,
    required this.accent,
    required this.isOutside,
  });

  final List<TrendChartPoint> points;
  final Color accent;
  final bool isOutside;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final values = points.map((point) => point.value!).toList();
    final min = values.reduce(math.min);
    final max = values.reduce(math.max);
    final range = max - min;
    final usableHeight = size.height - 24;

    final paint = Paint()
      ..color = isOutside ? AppTheme.warmRose : accent
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final dotPaint = Paint()..color = isOutside ? AppTheme.warmRose : accent;

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * size.width;
      final value = points[i].value!;
      final y = range == 0
          ? size.height / 2
          : size.height - 12 - ((value - min) / range) * usableHeight;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 2.5, dotPaint);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TrendSparklinePainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.isOutside != isOutside;
}
