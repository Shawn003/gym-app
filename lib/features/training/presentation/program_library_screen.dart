import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/reason_text.dart';
import '../domain/program_library.dart';
import '../domain/weekly_sets.dart';
import 'library_providers.dart';

/// Browse well-known programs. Read-only reference: pick exercises or days
/// from them into your routines; it never changes how weights are decided.
class ProgramLibraryScreen extends ConsumerWidget {
  const ProgramLibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(libraryFilterProvider);
    final ctrl = ref.read(libraryFilterProvider.notifier);
    final programs = ref.watch(filteredProgramsProvider);
    final undo = ref.watch(undoableLibraryChangeProvider).valueOrNull;

    LibraryFilter copy({
      Object? split = _keep,
      Object? days = _keep,
      Object? goal = _keep,
      Object? level = _keep,
      bool? cut,
    }) => LibraryFilter(
      split: split == _keep ? f.split : split as String?,
      days: days == _keep ? f.days : days as int?,
      goal: goal == _keep ? f.goal : goal as ProgramGoal?,
      level: level == _keep ? f.level : level as ProgramLevel?,
      cutFriendlyOnly: cut ?? f.cutFriendlyOnly,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Program library'),
        actions: [
          if (f.isActive)
            TextButton(onPressed: ctrl.clear, child: const Text('Clear')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.xxl),
        children: [
          if (undo != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                Space.s,
                Space.page,
                0,
              ),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.undo),
                  title: const Text('Last library change'),
                  subtitle: Text(undo.description),
                  trailing: TextButton(
                    onPressed: () async {
                      final d = await ref
                          .read(libraryChangeServiceProvider)
                          .undoLast();
                      if (d != null && context.mounted) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text('Undone: $d')));
                      }
                    },
                    child: const Text('Undo'),
                  ),
                ),
              ),
            ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: Space.page,
                vertical: Space.s,
              ),
              children: [
                FilterChip(
                  label: const Text('Cut-friendly'),
                  selected: f.cutFriendlyOnly,
                  onSelected: (v) => ctrl.set(copy(cut: v)),
                ),
                const SizedBox(width: Space.s),
                _MenuChip<int>(
                  label: f.days == null ? 'Days/week' : '${f.days} days',
                  selected: f.days != null,
                  options: const {
                    3: '3 days',
                    4: '4 days',
                    5: '5 days',
                    6: '6 days',
                  },
                  onSelected: (v) => ctrl.set(copy(days: v)),
                ),
                const SizedBox(width: Space.s),
                _MenuChip<String>(
                  label: f.split ?? 'Split',
                  selected: f.split != null,
                  options: {for (final s in librarySplits) s: s},
                  onSelected: (v) => ctrl.set(copy(split: v)),
                ),
                const SizedBox(width: Space.s),
                _MenuChip<ProgramGoal>(
                  label: f.goal?.label ?? 'Goal',
                  selected: f.goal != null,
                  options: {for (final g in ProgramGoal.values) g: g.label},
                  onSelected: (v) => ctrl.set(copy(goal: v)),
                ),
                const SizedBox(width: Space.s),
                _MenuChip<ProgramLevel>(
                  label: f.level?.label ?? 'Level',
                  selected: f.level != null,
                  options: {for (final l in ProgramLevel.values) l: l.label},
                  onSelected: (v) => ctrl.set(copy(level: v)),
                ),
                const SizedBox(width: Space.s),
                const FilterChip(
                  label: Text('Equipment: full gym'),
                  selected: true,
                  onSelected: null,
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(Space.page, 0, Space.page, Space.s),
            child: ReasonText(
              'Reference only. Anything you take goes through the app\'s '
              'own progression, variety and volume rules. All programs '
              'here need a full gym.',
            ),
          ),
          if (programs.isEmpty)
            EmptyState(
              icon: Icons.filter_alt_off,
              title: 'No programs match',
              message: 'Loosen a filter to see more.',
              actionLabel: 'Clear filters',
              onAction: ctrl.clear,
            ),
          for (final p in programs) _ProgramCard(program: p),
        ],
      ),
    );
  }
}

const _keep = Object();

class _MenuChip<T> extends StatelessWidget {
  const _MenuChip({
    required this.label,
    required this.selected,
    required this.options,
    required this.onSelected,
  });
  final String label;
  final bool selected;
  final Map<T, String> options;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T?>(
      onSelected: onSelected,
      itemBuilder: (_) => [
        const PopupMenuItem(value: null, child: Text('Any')),
        for (final MapEntry(:key, :value) in options.entries)
          PopupMenuItem(value: key, child: Text(value)),
      ],
      child: IgnorePointer(
        child: FilterChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) {},
          avatar: const Icon(Icons.arrow_drop_down, size: 18),
        ),
      ),
    );
  }
}

class _ProgramCard extends ConsumerWidget {
  const _ProgramCard({required this.program});
  final LibraryProgram program;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cut = ref.watch(programCutProvider(program.id));
    final v = ref.watch(programVolumeProvider(program.id));
    final legs = (v[TrainingMuscle.quads]! + v[TrainingMuscle.hamstrings]!) / 2;
    final status = StatusColors.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(Space.page, Space.s, Space.page, 0),
      child: InkWell(
        onTap: () => context.push('/library/${program.id}'),
        child: Padding(
          padding: const EdgeInsets.all(Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      program.name,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    '${program.sessionsPerWeek} days',
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
              Text(
                '${program.author} · ${program.splitLabel}',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: Space.s),
              Wrap(
                spacing: Space.xs,
                runSpacing: Space.xs,
                children: [
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(program.level.label),
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(program.goal.label),
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(
                      cut.ok ? Icons.check : Icons.warning_amber,
                      size: 16,
                      color: cut.ok ? status.good : status.warn,
                    ),
                    label: Text(cut.ok ? 'Cut-friendly' : 'Demanding in a cut'),
                  ),
                ],
              ),
              const SizedBox(height: Space.s),
              ReasonText(program.summary),
              ReasonText(
                'Legs ≈${legs.round()} sets/week (quads & hamstrings '
                'avg) · ${cut.reason}',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
