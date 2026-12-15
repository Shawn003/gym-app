import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../../../core/utils/enum_label.dart';
import '../../../core/utils/one_rep_max.dart';
import '../../stats/domain/dashboard_metrics.dart';
import '../../stats/domain/logged_set.dart';
import '../../stats/presentation/stats_providers.dart';
import '../../stats/presentation/widgets/trend_chart.dart';
import '../domain/dataset_exercise.dart';
import '../domain/exercise_history.dart';
import '../domain/library_builder.dart';
import '../domain/library_entry.dart';
import 'exercise_providers.dart';
import 'widgets/dataset_link_sheet.dart';
import 'widgets/image_viewer.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/section_card.dart';

/// One exercise: pictures, target muscles, instructions and — for exercises
/// you've done — your history (best set, est. 1RM trend, last sessions).
///
/// Opened either for a saved exercise ([exerciseId]) or for a dataset entry
/// you haven't used yet ([datasetId]).
class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({super.key, required int this.exerciseId})
    : datasetId = null;
  const ExerciseDetailScreen.dataset({
    super.key,
    required String this.datasetId,
  }) : exerciseId = null;

  final int? exerciseId;
  final String? datasetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = _resolve(ref);
    if (entry == null) {
      final loading =
          ref.watch(allExercisesProvider).isLoading ||
          ref.watch(datasetProvider).isLoading;
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: loading
              ? const CircularProgressIndicator()
              : const Text('Exercise not found.'),
        ),
      );
    }

    final ex = entry.exercise;
    final d = entry.dataset;
    return Scaffold(
      appBar: AppBar(
        title: Text(entry.name),
        actions: [
          if (ex != null && ex.isCustom)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(context, ref, ex),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.xxl),
        children: [
          if (d != null && d.imageAssets.isNotEmpty)
            _ImagePager(assets: d.imageAssets, title: entry.name),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, 0),
            child: _Summary(entry: entry),
          ),
          if (ex != null) _LinkRow(exercise: ex, linked: d),
          if (ex != null) _History(exercise: ex) else const _NotSavedNote(),
          if (d != null && d.instructions.isNotEmpty)
            _Instructions(steps: d.instructions),
        ],
      ),
    );
  }

  LibraryEntry? _resolve(WidgetRef ref) {
    final byId = ref.watch(datasetByIdProvider);
    if (exerciseId != null) {
      final all = ref.watch(allExercisesProvider).valueOrNull ?? const [];
      for (final e in all) {
        if (e.id == exerciseId) {
          return LibraryEntry.saved(e, dataset: linkedDataset(e, byId));
        }
      }
      return null;
    }
    final d = byId[datasetId];
    return d == null ? null : LibraryEntry.unsaved(d);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Exercise ex,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete exercise?'),
        content: Text('“${ex.name}” will be removed. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(exerciseRepositoryProvider).deleteCustom(ex.id);
    if (context.mounted) context.pop();
  }
}

/// Start/finish frames. Swipe, or tap to flip.
/// Start/finish frames side by side — big enough to see the movement. Tap
/// either to open it full screen (zoomable).
class _ImagePager extends StatelessWidget {
  const _ImagePager({required this.assets, required this.title});
  final List<String> assets;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = assets.length == 2 ? const ['Start', 'Finish'] : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, 0),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < assets.length; i++) ...[
                if (i > 0) const SizedBox(width: Space.s),
                Expanded(
                  child: GestureDetector(
                    onTap: () => showExerciseImages(
                      context,
                      assets: assets,
                      title: title,
                      initial: i,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        children: [
                          AspectRatio(
                            aspectRatio: 3 / 2,
                            child: Image.asset(assets[i], fit: BoxFit.cover),
                          ),
                          if (labels != null)
                            Positioned(
                              left: 6,
                              bottom: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: Space.s,
                                  vertical: Space.xxs,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  labels[i],
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          const Positioned(
                            right: 6,
                            top: 6,
                            child: Icon(
                              Icons.zoom_out_map,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: Space.s),
          Text(
            'Tap a picture to see it full screen',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.entry});
  final LibraryEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mechanic =
        entry.exercise?.mechanic ??
        switch (entry.dataset?.mechanic) {
          'compound' => Mechanic.compound,
          'isolation' => Mechanic.isolation,
          _ => null,
        };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(
              avatar: const Icon(Icons.sports_gymnastics, size: 18),
              label: Text(entry.equipment.label),
            ),
            if (mechanic != null) Chip(label: Text(mechanic.label)),
            if (entry.isCustom) const Chip(label: Text('Custom')),
          ],
        ),
        const SizedBox(height: Space.l),
        Text('Target muscles', style: theme.textTheme.titleSmall),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in entry.primaryMuscles)
              Chip(
                label: Text(m.label),
                backgroundColor: theme.colorScheme.primaryContainer,
                side: BorderSide.none,
              ),
            for (final m in entry.secondaryMuscles) Chip(label: Text(m.label)),
          ],
        ),
        if (entry.secondaryMuscles.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: Space.s),
            child: Text(
              'Highlighted = main target; others assist.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ),
      ],
    );
  }
}

/// Which picture-library entry this exercise uses, with a way to change it.
class _LinkRow extends ConsumerWidget {
  const _LinkRow({required this.exercise, required this.linked});
  final Exercise exercise;
  final DatasetExercise? linked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final String text = switch ((linked, exercise.linkStatus)) {
      (final DatasetExercise d, LinkStatus.auto) =>
        'Pictures from “${d.name}” (matched automatically)',
      (final DatasetExercise d, _) => 'Pictures from “${d.name}”',
      (null, LinkStatus.noMatch) => 'No pictures — you said none match',
      _ => 'No pictures yet',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ),
          TextButton(
            onPressed: () => showDatasetLinkSheet(context, ref, exercise),
            child: Text(linked == null ? 'Find pictures' : 'Change'),
          ),
        ],
      ),
    );
  }
}

class _History extends ConsumerWidget {
  const _History({required this.exercise});
  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sets = ref.watch(loggedSetsProvider).valueOrNull ?? const [];
    final sessions = recentSessionsFor(sets, exercise.id);
    final best = bestSetEver(sets, exercise.id);
    final trend = e1rmTrend(sets, exercise.id);

    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.xl, Space.l, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your history', style: theme.textTheme.titleMedium),
          const SizedBox(height: Space.s),
          if (sessions.isEmpty)
            Text(
              'No finished workouts with this exercise yet. Add it to a '
              'workout — your sets, best lift and progress will show here.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.outline,
              ),
            )
          else ...[
            if (best != null) _BestSet(best: best),
            const SizedBox(height: Space.m),
            TrendChartCard(
              title: 'Estimated 1RM',
              subtitle: trend.length < 3
                  ? 'Best set each session · low confidence: '
                        'needs ~${3 - trend.length} more session'
                        '${3 - trend.length == 1 ? '' : 's'} for a trend'
                  : 'Best set each session (Epley formula)',
              points: trend,
              valueSuffix: ' kg',
            ),
            const SizedBox(height: Space.l),
            Text(
              'Last ${sessions.length} session'
              '${sessions.length == 1 ? '' : 's'}',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: Space.xs),
            for (final s in sessions) _SessionRow(session: s),
          ],
        ],
      ),
    );
  }
}

class _BestSet extends StatelessWidget {
  const _BestSet({required this.best});
  final LoggedSet best;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e1rm = epleyOneRepMax(best.weight, best.reps);
    return SectionCard(
      child: Row(
        children: [
          Icon(Icons.emoji_events_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Best set: ${_kg(best.weight)} kg × ${best.reps}',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: Space.xxs),
                Text(
                  'Est. 1RM ${_kg(e1rm)} kg · '
                  '${DateFormat.yMMMd().format(best.date)} — '
                  'your heaviest working set once reps are accounted for',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session});
  final ExerciseSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sets = session.sets
        .map((s) => '${_kg(s.weight)}×${s.reps}${s.isWarmup ? ' (w)' : ''}')
        .join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              DateFormat('d MMM yy').format(session.date),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ),
          Expanded(child: Text(sets, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _NotSavedNote extends StatelessWidget {
  const _NotSavedNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.xl, Space.l, 0),
      child: Text(
        'You haven\'t done this one yet. Add it to a workout or routine and '
        'your history will appear here.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.outline,
        ),
      ),
    );
  }
}

class _Instructions extends StatelessWidget {
  const _Instructions({required this.steps});
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.xl, Space.l, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How to do it', style: theme.textTheme.titleMedium),
          const SizedBox(height: Space.s),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${i + 1}.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(steps[i], style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

String _kg(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
