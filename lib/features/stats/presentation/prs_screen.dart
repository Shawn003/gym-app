import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../domain/personal_records.dart';
import 'stats_providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_card.dart';

/// Personal records, derived from logged sets (never stored). One card per
/// exercise with its best e1RM, heaviest set, most reps and best set volume.
class PrsScreen extends ConsumerWidget {
  const PrsScreen({super.key, this.showAppBar = true});

  /// False when embedded in the Progress tab (which has its own app bar).
  final bool showAppBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncSets = ref.watch(loggedSetsProvider);
    final prs = ref.watch(exercisePrsProvider);

    return Scaffold(
      appBar: !showAppBar
          ? null
          : AppBar(title: const Text('Personal records')),
      body: asyncSets.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (_) {
          if (prs.isEmpty) {
            return const EmptyState(
              icon: Icons.emoji_events_outlined,
              title: 'No records yet',
              message:
                  'Finish a workout with some working sets and your PRs '
                  'appear here.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(Space.m),
            itemCount: prs.length,
            itemBuilder: (_, i) => _PrCard(prs: prs[i]),
          );
        },
      ),
    );
  }
}

class _PrCard extends StatelessWidget {
  const _PrCard({required this.prs});

  final ExercisePrs prs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: SectionCard(
        icon: Icons.emoji_events_outlined,
        title: prs.exerciseName,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${prs.totalSets} working sets logged',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
            const SizedBox(height: Space.m),
            Wrap(
              spacing: Space.m,
              runSpacing: Space.m,
              children: [
                _PrChip(
                  label: 'Est. 1RM',
                  value: '${_fmt(prs.bestE1rm.e1rm)} kg',
                  detail:
                      '${_fmt(prs.bestE1rm.weight)}×${prs.bestE1rm.reps} · ${_date(prs.bestE1rm.date)}',
                ),
                _PrChip(
                  label: 'Heaviest',
                  value: '${_fmt(prs.heaviest.weight)} kg',
                  detail: '×${prs.heaviest.reps} · ${_date(prs.heaviest.date)}',
                ),
                _PrChip(
                  label: 'Most reps',
                  value: '${prs.mostReps.reps}',
                  detail:
                      '@ ${_fmt(prs.mostReps.weight)} kg · ${_date(prs.mostReps.date)}',
                ),
                _PrChip(
                  label: 'Best set volume',
                  value:
                      '${_fmt(prs.bestSetVolume.weight * prs.bestSetVolume.reps)} kg',
                  detail:
                      '${_fmt(prs.bestSetVolume.weight)}×${prs.bestSetVolume.reps} · ${_date(prs.bestSetVolume.date)}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  String _date(DateTime d) => DateFormat.MMMd().format(d);
}

class _PrChip extends StatelessWidget {
  const _PrChip({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 150,
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: Space.xxs),
          Text(value, style: theme.textTheme.titleLarge),
          Text(
            detail,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}
