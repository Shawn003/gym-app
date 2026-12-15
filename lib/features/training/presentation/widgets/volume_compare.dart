import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/plan_volume.dart';
import '../../domain/weekly_sets.dart';

/// Weekly hard sets per muscle as bars against the shaded 10–20 band, with a
/// second value to compare (e.g. "you: 9").
class VolumeCompare extends StatelessWidget {
  const VolumeCompare({
    super.key,
    required this.primary,
    this.compare,
    this.compareLabel = 'you',
    this.only,
  });

  final WeeklyVolume primary;
  final WeeklyVolume? compare;
  final String compareLabel;

  /// Limit to these muscles (e.g. the ones a change affects).
  final List<TrainingMuscle>? only;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = StatusColors.of(context);
    const max = 30.0;
    return Column(
      children: [
        for (final m in only ?? TrainingMuscle.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: Row(
              children: [
                SizedBox(
                  width: 84,
                  child: Text(m.label, style: theme.textTheme.bodySmall),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final w = c.maxWidth;
                      final v = primary[m]!;
                      final color = v < weeklySetsLow || v > weeklySetsHigh
                          ? s.warn
                          : s.good;
                      final cmp = compare?[m];
                      return SizedBox(
                        height: 16,
                        child: Stack(
                          children: [
                            Positioned(
                              left: w * weeklySetsLow / max,
                              width: w * (weeklySetsHigh - weeklySetsLow) / max,
                              top: 0,
                              bottom: 0,
                              child: Container(
                                color: s.good.withValues(alpha: 0.13),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              top: 3,
                              bottom: 3,
                              width: w * (v / max).clamp(0.0, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: color,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                            // 10 and 20 marks on top, so the band edges stay
                          // visible where a bar crosses them.
                          for (final edge in [weeklySetsLow, weeklySetsHigh])
                            Positioned(
                              left: w * edge / max - 0.5,
                              top: 0,
                              bottom: 0,
                              width: 1,
                              child: Container(
                                  color: s.good.withValues(alpha: 0.7)),
                            ),
                          if (cmp != null)
                              Positioned(
                                left: (w * (cmp / max).clamp(0.0, 1.0)) - 1,
                                top: 0,
                                bottom: 0,
                                width: 2,
                                child: Container(
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(
                  width: 78,
                  child: Text(
                    compare == null
                        ? primary[m]!.toStringAsFixed(0)
                        : '${primary[m]!.toStringAsFixed(0)} · '
                              '$compareLabel ${compare![m]!.toStringAsFixed(0)}',
                    textAlign: TextAlign.end,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
