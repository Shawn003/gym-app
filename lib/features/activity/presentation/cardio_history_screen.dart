import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/enum_label.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_card.dart';
import '../../body/presentation/body_providers.dart';
import '../domain/activity.dart';
import '../domain/cardio_weeks.dart';
import 'activity_providers.dart';
import 'cardio_sheet.dart';

/// Every cardio session from the last year, by week (with weekly totals),
/// newest first. Tap an entry to edit it; ✕ deletes with Undo.
class CardioHistoryScreen extends ConsumerWidget {
  const CardioHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(cardioHistoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Cardio history')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => logCardio(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Log cardio'),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load cardio: $e')),
        data: (sessions) {
          if (sessions.isEmpty) {
            return const EmptyState(
              icon: Icons.directions_walk,
              title: 'No cardio yet',
              message:
                  'Cardio you log in the last year shows up here, '
                  'with weekly totals.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              Space.page,
              Space.s,
              Space.page,
              Space.xxl * 3,
            ),
            children: [
              for (final week in groupCardioByWeek(sessions)) ...[
                _WeekCard(week: week),
                const SizedBox(height: Space.section),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _WeekCard extends ConsumerWidget {
  const _WeekCard({required this.week});
  final CardioWeek week;

  static String _dayLabel(DateTime day) {
    final today = DateUtils.dateOnly(DateTime.now());
    if (day == today) return 'Today';
    if (day == DateTime(today.year, today.month, today.day - 1)) {
      return 'Yesterday';
    }
    return DateFormat('EEE, d MMM').format(day);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final weight = ref.watch(weightTrendProvider).average7;
    return SectionCard(
      icon: Icons.date_range,
      title: 'Week of ${DateFormat('d MMM').format(week.monday)}',
      trailing: Text(
        '${week.sessions} · ${week.minutes} min',
        style: theme.textTheme.labelLarge,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final MapEntry(key: day, value: entries)
              in week.days.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: Text(
                _dayLabel(day),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            for (final c in entries) CardioEntryRow(entry: c, weightKg: weight),
          ],
        ],
      ),
    );
  }
}

/// One entry: tap to edit, ✕ to delete (with Undo). Shared with the
/// Progress calendar.
class CardioEntryRow extends ConsumerWidget {
  const CardioEntryRow({super.key, required this.entry, this.weightKg});
  final CardioSession entry;
  final double? weightKg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = entry;
    final w = weightKg;
    return InkWell(
      onTap: () => editCardio(context, ref, c),
      borderRadius: BorderRadius.circular(Radii.s),
      child: Row(
        children: [
          const Icon(Icons.favorite_border, size: 18),
          const SizedBox(width: Space.s),
          Expanded(
            child: Text(
              '${c.kind.label} · ${c.minutes} min · '
              '${c.intensity.label.toLowerCase()}'
              '${w == null ? '' : ' · ≈${cardioKcal(kind: c.kind, intensity: c.intensity, minutes: c.minutes, weightKg: w).round()} kcal'}',
              style: theme.textTheme.bodyMedium,
            ),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.close, size: 18),
            onPressed: () => deleteCardioWithUndo(context, ref, c),
          ),
        ],
      ),
    );
  }
}
