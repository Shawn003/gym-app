import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/dashboard_metrics.dart';
import '../../../../core/theme/tokens.dart';

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

String _compact(double v) =>
    v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0);

/// A titled card wrapping a simple single-series line chart. Shows the latest
/// value up front, and tap/hover tooltips give the date + value per point.
/// Degrades gracefully: a hint at 0 points, a single value at 1, a line at ≥2.
class TrendChartCard extends StatelessWidget {
  const TrendChartCard({
    super.key,
    required this.title,
    required this.points,
    this.subtitle,
    this.valueSuffix = '',
    this.emptyHint,
  });

  final String title;
  final String? subtitle;
  final List<TrendPoint> points;
  final String valueSuffix;
  final String? emptyHint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.m, Space.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                    ],
                  ),
                ),
                if (points.length >= 2)
                  _LatestBadge(points: points, suffix: valueSuffix),
              ],
            ),
            const SizedBox(height: Space.m),
            SizedBox(height: 170, child: _body(context)),
            if (points.length >= 2)
              Padding(
                padding: const EdgeInsets.only(top: Space.xs, left: Space.xs),
                child: Text(
                  'Tap a point for its date & value · '
                  '${DateFormat.MMMd().format(points.first.date)} – '
                  '${DateFormat.MMMd().format(points.last.date)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    if (points.isEmpty) {
      return Center(
        child: Text(
          emptyHint ?? 'Log more workouts to see this trend.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
      );
    }
    if (points.length == 1) {
      final p = points.single;
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${_fmt(p.value)}$valueSuffix',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: Space.xs),
            Text(
              '${DateFormat.MMMd().format(p.date)} · one workout so far',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
        ),
      );
    }
    return _Chart(
      points: points,
      color: theme.colorScheme.primary,
      suffix: valueSuffix,
    );
  }
}

/// "latest" value shown at a glance in the card header.
class _LatestBadge extends StatelessWidget {
  const _LatestBadge({required this.points, required this.suffix});
  final List<TrendPoint> points;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = points.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          '${_fmt(last.value)}$suffix',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        Text(
          'latest · ${DateFormat.MMMd().format(last.date)}',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
      ],
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({
    required this.points,
    required this.color,
    required this.suffix,
  });

  final List<TrendPoint> points;
  final Color color;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].value),
    ];
    final maxY = points.map((p) => p.value).reduce((a, b) => a > b ? a : b);

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY * 1.2 + 1,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: theme.colorScheme.outlineVariant, strokeWidth: 0.5),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              interval: (points.length - 1).clamp(1, 999).toDouble(),
              getTitlesWidget: (value, meta) {
                final i = value.round();
                if (i < 0 || i >= points.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: Space.xs),
                  child: Text(
                    DateFormat.MMMd().format(points[i].date),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 38,
              getTitlesWidget: (value, meta) {
                if (value == meta.max || value == 0) {
                  return const SizedBox.shrink();
                }
                return Text(
                  _compact(value),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touched) => touched.map((s) {
              final i = s.x.round();
              final date = (i >= 0 && i < points.length)
                  ? DateFormat.MMMd().format(points[i].date)
                  : '';
              return LineTooltipItem(
                '$date\n${_compact(s.y)}$suffix',
                TextStyle(
                  color: theme.colorScheme.onInverseSurface,
                  fontWeight: FontWeight.w600,
                ),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: color,
            barWidth: 3,
            dotData: FlDotData(show: points.length <= 12),
            belowBarData: BarAreaData(
              show: true,
              color: color.withValues(alpha: 0.15),
            ),
          ),
        ],
      ),
    );
  }
}
