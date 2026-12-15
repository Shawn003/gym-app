import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/library_builder.dart';
import 'exercise_providers.dart';
import 'widgets/dataset_link_sheet.dart';
import 'widgets/exercise_thumb.dart';
import '../../../core/theme/tokens.dart';

/// Lets the user decide how their exercises map onto the picture library.
/// Two lists, busiest exercises first:
///  * "Pick a match" — no confident match (or a custom exercise): confirm the
///    top suggestion in one tap, choose another, or say none fits.
///  * "Matched automatically" — confirm all in one tap, or change any.
/// Nothing here changes logged history; only pictures/instructions attach.
class ExerciseLinkReviewScreen extends ConsumerWidget {
  const ExerciseLinkReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final queue = ref.watch(reviewQueueProvider);
    final loading = ref.watch(datasetProvider).isLoading;

    return Scaffold(
      appBar: AppBar(title: const Text('Match exercise pictures')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : queue.isEmpty
          ? _AllDone(theme: theme)
          : ListView(
              padding: const EdgeInsets.only(bottom: Space.xxl),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.s),
                  child: Text(
                    'Linking adds pictures and instructions to an '
                    'exercise. Your logged sets never change.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ),
                if (queue.needsChoice.isNotEmpty) ...[
                  _Header(
                    title: 'Pick a match',
                    subtitle: '${queue.needsChoice.length} not sure',
                  ),
                  for (final item in queue.needsChoice)
                    _NeedsChoiceTile(item: item),
                ],
                if (queue.autoLinked.isNotEmpty) ...[
                  _Header(
                    title: 'Matched automatically',
                    subtitle: 'Same name, or a known gym name for it',
                    action: TextButton(
                      onPressed: () => ref
                          .read(exerciseLinkServiceProvider)
                          .confirmAuto(
                            queue.autoLinked.map((i) => i.exercise.id),
                          ),
                      child: Text('Confirm all ${queue.autoLinked.length}'),
                    ),
                  ),
                  for (final item in queue.autoLinked)
                    _AutoLinkedTile(item: item),
                ],
              ],
            ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.subtitle, this.action});
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.s, Space.xs),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

String _usedLabel(ReviewItem item) =>
    item.timesUsed == 0 ? 'Your custom exercise' : 'Used ${item.timesUsed}×';

class _NeedsChoiceTile extends ConsumerWidget {
  const _NeedsChoiceTile({required this.item});
  final ReviewItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final best = item.match?.best;
    return Card(
      margin: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.s),
      child: Padding(
        padding: const EdgeInsets.all(Space.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.exercise.name, style: theme.textTheme.titleSmall),
            Text(
              _usedLabel(item),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
            const SizedBox(height: Space.s),
            if (best != null)
              Row(
                children: [
                  ExerciseThumb(
                    asset: best.imageAssets.isEmpty
                        ? null
                        : best.imageAssets.first,
                  ),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Best guess',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                        Text(best.name, style: theme.textTheme.bodyLarge),
                      ],
                    ),
                  ),
                ],
              )
            else
              Text('No close match found.', style: theme.textTheme.bodyMedium),
            const SizedBox(height: Space.s),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (best != null)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => ref
                        .read(exerciseLinkServiceProvider)
                        .confirm(item.exercise, best),
                    child: const Text('Yes, that one'),
                  ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () =>
                      showDatasetLinkSheet(context, ref, item.exercise),
                  child: Text(best == null ? 'Search' : 'Choose another'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AutoLinkedTile extends ConsumerWidget {
  const _AutoLinkedTile({required this.item});
  final ReviewItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final linked = item.linked;
    return ListTile(
      minTileHeight: 72,
      leading: ExerciseThumb(
        asset: linked == null || linked.imageAssets.isEmpty
            ? null
            : linked.imageAssets.first,
      ),
      title: Text(item.exercise.name),
      subtitle: Text(
        '→ ${linked?.name ?? 'unknown'} · ${_usedLabel(item)}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: TextButton(
        onPressed: () => showDatasetLinkSheet(context, ref, item.exercise),
        child: const Text('Change'),
      ),
    );
  }
}

class _AllDone extends StatelessWidget {
  const _AllDone({required this.theme});
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_outline,
              size: 48,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: Space.m),
            Text(
              'All your exercises are matched',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: Space.xs),
            Text(
              'You can change any match from the exercise\'s page.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
