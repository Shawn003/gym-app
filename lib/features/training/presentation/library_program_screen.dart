import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/reason_text.dart';
import '../../../core/widgets/section_card.dart';
import '../../exercises/domain/library_builder.dart';
import '../../exercises/presentation/exercise_providers.dart';
import '../../exercises/presentation/widgets/exercise_thumb.dart';
import '../domain/program_library.dart';
import '../domain/program_templates.dart';
import 'library_pick.dart';
import 'library_providers.dart';
import 'widgets/volume_compare.dart';

/// One library program: who it's for, how demanding it is in a cut, its
/// weekly volume vs yours, and its days with pictures. Tap an exercise to
/// take it into your routines; copy a whole day as a routine.
class LibraryProgramScreen extends ConsumerWidget {
  const LibraryProgramScreen({super.key, required this.programId});

  final String programId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = libraryPrograms.firstWhere((p) => p.id == programId);
    final cut = ref.watch(programCutProvider(p.id));
    final volume = ref.watch(programVolumeProvider(p.id));
    final mine = ref.watch(currentVolumeProvider);
    final sessions = ref.watch(usualSessionsPerWeekProvider);

    // Each distinct day once, with how often it appears in the week.
    final counts = <String, int>{};
    final distinct = <ProgramDay>[];
    for (final d in p.days) {
      if (!counts.containsKey(d.name)) distinct.add(d);
      counts[d.name] = (counts[d.name] ?? 0) + 1;
    }

    return Scaffold(
      appBar: AppBar(title: Text(p.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.page,
          Space.s,
          Space.page,
          Space.xxl,
        ),
        children: [
          Text('${p.author} · ${p.source}', style: theme.textTheme.bodySmall),
          const SizedBox(height: Space.s),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              Chip(label: Text(p.level.label)),
              Chip(label: Text(p.goal.label)),
              Chip(label: Text('${p.sessionsPerWeek} days/week')),
              Chip(label: Text(p.splitLabel)),
              Chip(label: Text(p.equipment)),
            ],
          ),
          const SizedBox(height: Space.s),
          Text(p.summary, style: theme.textTheme.bodyMedium),
          const SizedBox(height: Space.m),
          SectionCard(
            icon: cut.ok ? Icons.check_circle : Icons.warning_amber_rounded,
            title: cut.ok ? 'Cut-friendly' : 'Demanding in a cut',
            child: ReasonText(cut.reason),
          ),
          if (p.progressionNote != null) ...[
            const SizedBox(height: Space.m),
            SectionCard(
              icon: Icons.trending_up,
              title: 'Progression',
              child: ReasonText(p.progressionNote!, maxLines: 6),
            ),
          ],
          const SizedBox(height: Space.m),
          SectionCard(
            icon: Icons.stacked_bar_chart,
            title: 'Weekly hard sets per muscle',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ReasonText(
                  'Bar = this program as written. Line = your current '
                  'rotation at your usual ${sessions.toStringAsFixed(1)} '
                  'sessions/week. Shaded = 10–20 sets, the range that keeps '
                  'muscle.',
                ),
                const SizedBox(height: Space.m),
                VolumeCompare(primary: volume, compare: mine),
              ],
            ),
          ),
          const SizedBox(height: Space.l),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Tap.button),
            ),
            onPressed: () async {
              if (await useLibraryProgram(context, ref, p) && context.mounted) {
                context.go('/today');
              }
            },
            icon: const Icon(Icons.play_arrow),
            label: const Text('Use this program'),
          ),
          const SizedBox(height: Space.l),
          Text('Days', style: theme.textTheme.titleLarge),
          const ReasonText(
            'Tap an exercise to add it to one of your '
            'routines. Main lifts in your routines are protected.',
          ),
          const SizedBox(height: Space.s),
          for (final d in distinct) ...[
            _DayCard(program: p, day: d, timesPerWeek: counts[d.name]!),
            const SizedBox(height: Space.m),
          ],
          ReasonText(
            'Source: ${p.source}. Structure only, entered by hand; '
            'credit to ${p.author}.',
          ),
        ],
      ),
    );
  }
}

class _DayCard extends ConsumerWidget {
  const _DayCard({
    required this.program,
    required this.day,
    required this.timesPerWeek,
  });
  final LibraryProgram program;
  final ProgramDay day;
  final int timesPerWeek;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final exercises = ref.watch(allExercisesProvider).valueOrNull ?? const [];
    final datasets = ref.watch(datasetByIdProvider);
    String? thumb(String name) {
      for (final e in exercises) {
        if (e.name == name && !e.isCustom) {
          final d = linkedDataset(e, datasets);
          return d == null || d.imageAssets.isEmpty
              ? null
              : d.imageAssets.first;
        }
      }
      return null;
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.l),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${day.name}${timesPerWeek > 1 ? '  ×$timesPerWeek a week' : ''}',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        copyLibraryDay(context, ref, program.name, day),
                    icon: const Icon(Icons.content_copy, size: 18),
                    label: const Text('Copy as routine'),
                  ),
                ],
              ),
            ),
            for (final s in day.slots)
              ListTile(
                minTileHeight: Tap.min + 8,
                leading: ExerciseThumb(asset: thumb(s.exercise), size: 48),
                title: Text(s.exercise),
                subtitle: Text(
                  '${s.sets} × ${s.repMin}–${s.repMax} · rest '
                  '${s.restSec ~/ 60}:${(s.restSec % 60).toString().padLeft(2, '0')}',
                ),
                trailing: const Icon(Icons.add_circle_outline),
                onTap: () => libraryExerciseActions(context, ref, s),
              ),
          ],
        ),
      ),
    );
  }
}
