import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/enums.dart';
import '../../../core/utils/enum_label.dart';
import '../domain/exercise_filter.dart';
import '../domain/library_entry.dart';
import 'exercise_providers.dart';
import 'widgets/exercise_thumb.dart';
import '../../../core/theme/tokens.dart';

class ExerciseLibraryScreen extends ConsumerWidget {
  const ExerciseLibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final asyncAll = ref.watch(allExercisesProvider);
    final asyncDataset = ref.watch(datasetProvider);
    final filter = ref.watch(exerciseFilterProvider);
    final controller = ref.read(exerciseFilterProvider.notifier);
    final filtered = ref.watch(filteredEntriesProvider);
    final review = ref.watch(reviewQueueProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercises'),
        actions: [
          if (filter.isActive)
            TextButton(onPressed: controller.clear, child: const Text('Clear')),
          IconButton(
            tooltip: 'About the exercise pictures',
            icon: const Icon(Icons.info_outline),
            onPressed: () => _showCredits(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/exercises/add'),
        icon: const Icon(Icons.add),
        label: const Text('Custom'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.s),
            child: SearchBar(
              hintText: 'Search exercises',
              leading: const Icon(Icons.search),
              onChanged: controller.setQuery,
              trailing: [
                if (filter.query.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: () => controller.setQuery(''),
                  ),
              ],
            ),
          ),
          _FilterButtons(filter: filter),
          if (!review.isEmpty)
            _ReviewBanner(
              count: review.count,
              onTap: () => context.push('/exercises/review'),
            ),
          const Divider(height: 1),
          if (asyncDataset.hasError)
            Padding(
              padding: const EdgeInsets.all(Space.l),
              child: Text(
                'Couldn\'t load the picture library: ${asyncDataset.error}',
              ),
            ),
          Expanded(
            child: asyncAll.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (_) {
                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.xxl),
                      child: Text(
                        'No exercises match your filters.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, i) => _ExerciseTile(
                    key: ValueKey(filtered[i].key),
                    entry: filtered[i],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Row of buttons that open the muscle / equipment multi-select sheets, plus a
/// "Custom" toggle. Shows a count badge when filters are active.
class _FilterButtons extends ConsumerWidget {
  const _FilterButtons({required this.filter});

  final ExerciseFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(exerciseFilterProvider.notifier);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: Row(
        children: [
          FilterChip(
            avatar: const Icon(Icons.fitness_center, size: 18),
            label: Text(
              filter.muscles.isEmpty
                  ? 'Muscle'
                  : 'Muscle (${filter.muscles.length})',
            ),
            selected: filter.muscles.isNotEmpty,
            onSelected: (_) => _openMuscleSheet(context, ref),
          ),
          const SizedBox(width: Space.s),
          FilterChip(
            avatar: const Icon(Icons.sports_gymnastics, size: 18),
            label: Text(
              filter.equipment.isEmpty
                  ? 'Equipment'
                  : 'Equipment (${filter.equipment.length})',
            ),
            selected: filter.equipment.isNotEmpty,
            onSelected: (_) => _openEquipmentSheet(context, ref),
          ),
          const SizedBox(width: Space.s),
          FilterChip(
            label: const Text('Custom only'),
            selected: filter.customOnly,
            onSelected: (_) => controller.toggleCustomOnly(),
          ),
        ],
      ),
    );
  }

  void _openMuscleSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => _MultiSelectSheet<Muscle>(
        title: 'Filter by muscle',
        values: Muscle.values,
        labelOf: (m) => m.label,
        selectedOf: () => ref.read(exerciseFilterProvider).muscles,
        onToggle: ref.read(exerciseFilterProvider.notifier).toggleMuscle,
      ),
    );
  }

  void _openEquipmentSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => _MultiSelectSheet<Equipment>(
        title: 'Filter by equipment',
        values: Equipment.values,
        labelOf: (e) => e.label,
        selectedOf: () => ref.read(exerciseFilterProvider).equipment,
        onToggle: ref.read(exerciseFilterProvider.notifier).toggleEquipment,
      ),
    );
  }
}

/// Reusable wrap-of-chips multi-select bottom sheet, kept live via a Consumer.
class _MultiSelectSheet<T> extends ConsumerWidget {
  const _MultiSelectSheet({
    required this.title,
    required this.values,
    required this.labelOf,
    required this.selectedOf,
    required this.onToggle,
  });

  final String title;
  final List<T> values;
  final String Function(T) labelOf;
  final Set<T> Function() selectedOf;
  final void Function(T) onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Rebuild when the filter changes so chip selection stays in sync.
    ref.watch(exerciseFilterProvider);
    final selected = selectedOf();
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: Space.m),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in values)
                FilterChip(
                  label: Text(labelOf(value)),
                  selected: selected.contains(value),
                  onSelected: (_) => onToggle(value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile({super.key, required this.entry});

  final LibraryEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = entry.primaryMuscles.map((m) => m.label).join(', ');
    return ListTile(
      minTileHeight: 72,
      leading: ExerciseThumb(asset: entry.thumbnail),
      title: Text(entry.name),
      subtitle: Text(
        '${entry.equipment.label} · $primary',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: entry.isCustom
          ? Chip(
              label: const Text('Custom'),
              visualDensity: VisualDensity.compact,
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            )
          : null,
      onTap: () => context.push(
        entry.isSaved
            ? '/exercises/${entry.exercise!.id}'
            : '/exercises/db/${entry.dataset!.id}',
      ),
    );
  }
}

/// Nudge to match exercises that have history but no (confirmed) picture.
class _ReviewBanner extends StatelessWidget {
  const _ReviewBanner({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.xs, Space.l, Space.s),
      child: Material(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.m),
            child: Row(
              children: [
                Icon(
                  Icons.image_search,
                  color: theme.colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Text(
                    '$count of your exercises need a picture match',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
                Text(
                  'Review',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _showCredits(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Exercise pictures'),
      content: const Text(
        'Pictures, muscles and instructions come from free-exercise-db '
        '(github.com/yuhonas/free-exercise-db), derived from '
        'wrkout/exercises.json. Released into the public domain under the '
        'Unlicense. Bundled with the app, so it works offline.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
