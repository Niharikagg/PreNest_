import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'trend_models.dart';

class TrendLineChart extends StatefulWidget {
  const TrendLineChart({required this.points, required this.unit, super.key});

  final List<TrendChartPoint> points;
  final String unit;

  @override
  State<TrendLineChart> createState() => _TrendLineChartState();
}

class _TrendLineChartState extends State<TrendLineChart> {
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = _latestAvailableIndex(widget.points);
  }

  @override
  void didUpdateWidget(covariant TrendLineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.points, widget.points)) {
      _selectedIndex = _latestAvailableIndex(widget.points);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected =
        _selectedIndex != null && _selectedIndex! < widget.points.length
        ? widget.points[_selectedIndex!]
        : null;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 236,
          child: LayoutBuilder(
            builder: (context, constraints) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) {
                final index = _nearestPointIndex(
                  details.localPosition,
                  Size(constraints.maxWidth, 236),
                  widget.points,
                );
                if (index != null) setState(() => _selectedIndex = index);
              },
              child: CustomPaint(
                key: const ValueKey('trend-line-chart-canvas'),
                painter: _TrendChartPainter(
                  points: widget.points,
                  selectedIndex: _selectedIndex,
                  color: AppTheme.primaryTeal,
                  labelColor: AppTheme.textMuted,
                  gridColor: AppTheme.borderLight,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (selected?.value != null)
          Text(
            'Selected reading: ${_formatValue(selected!.value!)} ${widget.unit} · ${_formatDate(selected.date)}',
            key: const ValueKey('trend-selected-reading'),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          )
        else
          Text(
            'Tap a plotted point to inspect its reading.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  int? _nearestPointIndex(
    Offset position,
    Size size,
    List<TrendChartPoint> points,
  ) {
    const left = 52.0;
    const right = 24.0;
    const top = 14.0;
    const bottom = 34.0;
    final available = <(int, double)>[
      for (var index = 0; index < points.length; index++)
        if (points[index].value != null) (index, points[index].value!),
    ];
    if (available.isEmpty || size.width <= left + right) return null;

    final values = available.map((entry) => entry.$2).toList();
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final range = maxValue - minValue;
    final padding = range == 0
        ? math.max(maxValue.abs() * 0.1, 1)
        : range * 0.15;
    final yMin = minValue - padding;
    final yMax = maxValue + padding;
    final dates = points.map((point) => point.date).toList();
    final minDate = dates.reduce((a, b) => a.isBefore(b) ? a : b);
    final maxDate = dates.reduce((a, b) => a.isAfter(b) ? a : b);
    final dateRange = maxDate.difference(minDate).inMicroseconds;
    final plotWidth = size.width - left - right;
    final plotHeight = size.height - top - bottom;

    var closestIndex = -1;
    var closestDistance = 18.0;
    for (final (index, value) in available) {
      final date = points[index].date;
      final x = dateRange == 0
          ? left + plotWidth / 2
          : left +
                date.difference(minDate).inMicroseconds / dateRange * plotWidth;
      final y = top + (yMax - value) / (yMax - yMin) * plotHeight;
      final distance = (Offset(x, y) - position).distance;
      if (distance < closestDistance) {
        closestDistance = distance;
        closestIndex = index;
      }
    }
    return closestIndex < 0 ? null : closestIndex;
  }
}

class _TrendChartPainter extends CustomPainter {
  const _TrendChartPainter({
    required this.points,
    required this.selectedIndex,
    required this.color,
    required this.labelColor,
    required this.gridColor,
  });

  final List<TrendChartPoint> points;
  final int? selectedIndex;
  final Color color;
  final Color labelColor;
  final Color gridColor;

  static const _left = 52.0;
  static const _right = 24.0;
  static const _top = 14.0;
  static const _bottom = 34.0;

  @override
  void paint(Canvas canvas, Size size) {
    final available = <(int, double)>[
      for (var index = 0; index < points.length; index++)
        if (points[index].value != null) (index, points[index].value!),
    ];
    if (available.isEmpty || size.width <= _left + _right) return;

    final values = available.map((entry) => entry.$2).toList();
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final range = maxValue - minValue;
    final padding = range == 0
        ? math.max(maxValue.abs() * 0.1, 1)
        : range * 0.15;
    final yMin = minValue - padding;
    final yMax = maxValue + padding;
    final dates = points.map((point) => point.date).toList();
    final minDate = dates.reduce((a, b) => a.isBefore(b) ? a : b);
    final maxDate = dates.reduce((a, b) => a.isAfter(b) ? a : b);
    final dateRange = maxDate.difference(minDate).inMicroseconds;
    final plotWidth = size.width - _left - _right;
    final plotHeight = size.height - _top - _bottom;
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.65)
      ..strokeWidth = 1;
    final textStyle = TextStyle(color: labelColor, fontSize: 10);
    for (var tick = 0; tick <= 3; tick++) {
      final y = _top + plotHeight * tick / 3;
      canvas.drawLine(
        Offset(_left, y),
        Offset(size.width - _right, y),
        gridPaint,
      );
      final value = yMax - (yMax - yMin) * tick / 3;
      _paintText(
        canvas,
        _formatValue(value),
        textStyle,
        Offset(0, y - 7),
        maxWidth: _left - 6,
        textAlign: TextAlign.right,
      );
    }

    final pointOffsets = <Offset?>[];
    for (var index = 0; index < points.length; index++) {
      final value = points[index].value;
      if (value == null) {
        pointOffsets.add(null);
        continue;
      }
      final date = points[index].date;
      final x = dateRange == 0
          ? _left + plotWidth / 2
          : _left +
                date.difference(minDate).inMicroseconds / dateRange * plotWidth;
      final y = _top + (yMax - value) / (yMax - yMin) * plotHeight;
      pointOffsets.add(Offset(x, y));
    }

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var index = 1; index < pointOffsets.length; index++) {
      final previous = pointOffsets[index - 1];
      final current = pointOffsets[index];
      if (previous != null && current != null) {
        canvas.drawLine(previous, current, linePaint);
      }
    }

    final pointPaint = Paint()..color = color;
    for (var index = 0; index < pointOffsets.length; index++) {
      final point = pointOffsets[index];
      if (point == null) continue;
      if (index == selectedIndex) {
        canvas.drawCircle(
          point,
          9,
          Paint()
            ..color = color.withValues(alpha: 0.18)
            ..style = PaintingStyle.fill,
        );
      }
      canvas.drawCircle(point, index == selectedIndex ? 6 : 4, pointPaint);
    }

    final labelIndices = _dateLabelIndices(points.length);
    const labelWidth = 52.0;
    for (final index in labelIndices) {
      final pointDate = points[index].date;
      final x = dateRange == 0
          ? _left + plotWidth / 2
          : _left +
                pointDate.difference(minDate).inMicroseconds /
                    dateRange *
                    plotWidth;
      final maxLabelLeft = math.max(2.0, size.width - labelWidth - 2.0);
      final labelLeft = (x - labelWidth / 2)
          .clamp(2.0, maxLabelLeft)
          .toDouble();
      _paintText(
        canvas,
        _formatAxisDate(pointDate),
        textStyle,
        Offset(labelLeft, size.height - _bottom + 10),
        maxWidth: labelWidth,
        textAlign: TextAlign.center,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendChartPainter oldDelegate) =>
      !identical(points, oldDelegate.points) ||
      selectedIndex != oldDelegate.selectedIndex ||
      color != oldDelegate.color ||
      labelColor != oldDelegate.labelColor ||
      gridColor != oldDelegate.gridColor;
}

int? _latestAvailableIndex(List<TrendChartPoint> points) {
  for (var index = points.length - 1; index >= 0; index--) {
    if (points[index].value != null) return index;
  }
  return null;
}

List<int> _dateLabelIndices(int count) {
  if (count <= 5) return List.generate(count, (index) => index);
  return {0, (count - 1) ~/ 3, 2 * (count - 1) ~/ 3, count - 1}.toList();
}

void _paintText(
  Canvas canvas,
  String text,
  TextStyle style,
  Offset offset, {
  required double maxWidth,
  required TextAlign textAlign,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textAlign: textAlign,
    maxLines: 1,
  )..layout(minWidth: maxWidth, maxWidth: maxWidth);
  painter.paint(canvas, offset);
}

String _formatValue(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

String _formatAxisDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]}';
}

String _formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}
