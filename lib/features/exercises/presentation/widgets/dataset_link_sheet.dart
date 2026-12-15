import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database.dart';
import '../../domain/dataset_exercise.dart';
import '../../domain/dataset_matcher.dart';
import '../exercise_providers.dart';
import 'exercise_thumb.dart';

/// What the user chose in [showDatasetLinkSheet].
sealed class LinkChoice {
  const LinkChoice();
}

class LinkTo extends LinkChoice {
  const LinkTo(this.dataset);
  final DatasetExercise dataset;
}

class NoMatch extends LinkChoice {
  const NoMatch();
}

/// Lets the user pick which dataset entry [exercise] is — suggestions first,
/// then search across the whole library — or say nothing matches. Applies the
/// choice (link or no-match) before returning it. Returns null if dismissed.
Future<LinkChoice?> showDatasetLinkSheet(
  BuildContext context,
  WidgetRef ref,
  Exercise exercise,
) async {
  final choice = await showModalBottomSheet<LinkChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _LinkSheet(exercise: exercise),
  );
  final service = ref.read(exerciseLinkServiceProvider);
  switch (choice) {
    case LinkTo(:final dataset):
      await service.confirm(exercise, dataset);
    case NoMatch():
      await service.markNoMatch(exercise);
    case null:
      break;
  }
  return choice;
}

class _LinkSheet extends ConsumerStatefulWidget {
  const _LinkSheet({required this.exercise});
  final Exercise exercise;

  @override
  ConsumerState<_LinkSheet> createState() => _LinkSheetState();
}

class _LinkSheetState extends ConsumerState<_LinkSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final training = ref.watch(trainingDatasetProvider);
    final ex = widget.exercise;

    final List<DatasetExercise> options;
    final String heading;
    if (_query.trim().isEmpty) {
      options = matchExercise(
        name: ex.name,
        equipment: ex.equipment,
        primaryMuscles: ex.primaryMuscles,
        dataset: training,
      ).candidates.map((c) => c.exercise).toList();
      heading = options.isEmpty
          ? 'No close matches — search below'
          : 'Closest matches';
    } else {
      final q = _query.trim().toLowerCase();
      options = training
          .where((d) => d.name.toLowerCase().contains(q))
          .take(40)
          .toList();
      heading = options.isEmpty ? 'No results' : 'Search results';
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Which exercise is “${ex.name}”?',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'This only adds pictures and instructions. '
                  'Your logged sets stay exactly as they are.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
                const SizedBox(height: 12),
                SearchBar(
                  hintText: 'Search all exercises',
                  leading: const Icon(Icons.search),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(heading, style: theme.textTheme.labelLarge),
                ),
                for (final d in options)
                  ListTile(
                    minTileHeight: 72,
                    leading: ExerciseThumb(
                      asset: d.imageAssets.isEmpty ? null : d.imageAssets.first,
                    ),
                    title: Text(d.name),
                    subtitle: Text(
                      [
                        d.equipment,
                        ...d.primaryMuscles,
                      ].whereType<String>().join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.pop(context, LinkTo(d)),
                  ),
                const Divider(),
                ListTile(
                  minTileHeight: 64,
                  leading: const Icon(Icons.block),
                  title: const Text('None of these — keep without pictures'),
                  onTap: () => Navigator.pop(context, const NoMatch()),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
