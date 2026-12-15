import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../body/domain/weight_trend.dart';

/// Daily weigh-ins as faint dots with the 7-day average as the main line —
/// so the eye follows the trend, not the daily noise. Y axis fits your range.
class WeightChart extends StatelessWidget {
  const WeightChart({super.key, required this.days});

  final List<DailyWeight> days;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (days.length < 2) {
      return SizedBox(
        height: 180,
        child: Center(
          child: Text(
            'Weigh in on a few mornings to see your trend.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    final first = days.first.day;
    double x(DateTime d) => d.difference(first).inDays.toDouble();
    final avg = rollingAverage(days);
    final all = days.map((d) => d.weight);
    final lo = all.reduce((a, b) => a < b ? a : b);
    final hi = all.reduce((a, b) => a > b ? a : b);
    final pad = ((hi - lo) * 0.15).clamp(0.5, 5.0);
    final span = x(days.last.day);

    return SizedBox(
      height: 200,
      child: LineChart(
        LineChartData(
          minY: (lo - pad).floorToDouble(),
          maxY: (hi + pad).ceilToDouble(),
          minX: 0,
          maxX: span == 0 ? 1 : span,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: theme.colorScheme.outlineVariant,
              strokeWidth: 0.5,
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                getTitlesWidget: (v, meta) => v == meta.max || v == meta.min
                    ? const SizedBox.shrink()
                    : Text(
                        v.toStringAsFixed(0),
                        style: theme.textTheme.labelSmall,
                      ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: span <= 0 ? 1 : span,
                getTitlesWidget: (v, meta) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    DateFormat.MMMd().format(
                      first.add(Duration(days: v.round())),
                    ),
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    '${DateFormat.MMMd().format(first.add(Duration(days: s.x.round())))}\n'
                    '${s.y.toStringAsFixed(1)} kg${s.barIndex == 1 ? ' (7-day avg)' : ''}',
                    TextStyle(color: theme.colorScheme.onInverseSurface),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (final d in days) FlSpot(x(d.day), d.weight)],
              barWidth: 0,
              color: Colors.transparent,
              dotData: FlDotData(
                getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                  radius: 3,
                  color: theme.colorScheme.onSurfaceVariant.withValues(
                    alpha: 0.5,
                  ),
                  strokeWidth: 0,
                ),
              ),
            ),
            LineChartBarData(
              spots: [for (final d in avg) FlSpot(x(d.day), d.weight)],
              isCurved: true,
              barWidth: 3,
              color: theme.colorScheme.primary,
              dotData: const FlDotData(show: false),
            ),
          ],
        ),
      ),
    );
  }
}
