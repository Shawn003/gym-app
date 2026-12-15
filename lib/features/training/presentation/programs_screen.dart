import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/reason_text.dart';
import '../../exercises/presentation/exercise_providers.dart';
import '../domain/program_templates.dart';
import '../domain/rotation.dart';
import 'training_providers.dart';

/// Ready-made fat-loss programs. Pick one and it becomes your rotation.
class ProgramsScreen extends ConsumerWidget {
  const ProgramsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Programs')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.page,
          Space.s,
          Space.page,
          Space.xxl,
        ),
        children: [
          Text('Built for a cut', style: theme.textTheme.titleLarge),
          const SizedBox(height: Space.xs),
          const ReasonText(
            'No split burns fat by itself — your calorie deficit does that. In '
            'a cut, lifting\'s job is to keep your muscle so the weight you '
            'lose is fat. Every program: heavy compounds first (4 hard sets), '
            'accessories after (3 sets), ~10–20 hard sets per muscle per week. '
            'Main lifts stay the same so progress is visible; 2 accessories '
            'switch each session to their alternatives (shown as “or:”) for '
            'variety. Your past numbers on these exercises carry over.',
            maxLines: 12,
          ),
          const SizedBox(height: Space.l),
          for (final p in programTemplates) ...[
            _ProgramCard(program: p),
            const SizedBox(height: Space.section),
          ],
        ],
      ),
    );
  }
}

class _ProgramCard extends ConsumerStatefulWidget {
  const _ProgramCard({required this.program});
  final ProgramTemplate program;

  @override
  ConsumerState<_ProgramCard> createState() => _ProgramCardState();
}

class _ProgramCardState extends ConsumerState<_ProgramCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = widget.program;
    final exercises = ref.watch(allExercisesProvider).valueOrNull ?? const [];
    final usage = ref.watch(exerciseUsageProvider).valueOrNull ?? const {};
    int timesDone(String name) {
      for (final e in exercises) {
        if (e.name == name && !e.isCustom) return usage[e.id] ?? 0;
      }
      return 0;
    }

    final rotation = rotationOf(
      ref.watch(routinePlansProvider).valueOrNull ?? const [],
    );
    final active =
        rotation.length == p.days.length &&
        [
          for (var i = 0; i < p.days.length; i++)
            p.days[i].name == rotation[i].name,
        ].every((x) => x);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(p.name, style: theme.textTheme.titleLarge),
                ),
                Chip(label: Text(p.daysLabel)),
              ],
            ),
            Text(p.summary, style: theme.textTheme.bodyMedium),
            const SizedBox(height: Space.s),
            Wrap(
              spacing: Space.xs,
              runSpacing: Space.xs,
              children: [
                for (final d in p.days)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(d.name),
                  ),
              ],
            ),
            const SizedBox(height: Space.s),
            for (final w in p.whyItWorks)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.check,
                      size: 16,
                      color: StatusColors.of(context).good,
                    ),
                    const SizedBox(width: Space.s),
                    Expanded(child: ReasonText(w)),
                  ],
                ),
              ),
            ReasonText('Best for: ${p.bestFor}'),
            TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
              label: Text(_expanded ? 'Hide exercises' : 'Show exercises'),
            ),
            if (_expanded)
              for (final d in p.days) ...[
                Padding(
                  padding: const EdgeInsets.only(
                    top: Space.s,
                    bottom: Space.xs,
                  ),
                  child: Text(d.name, style: theme.textTheme.titleSmall),
                ),
                for (final s in d.slots)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.xxs),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.exercise,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                            Text(
                              '${s.sets} × ${s.repMin}–${s.repMax}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(
                              width: 72,
                              child: Text(
                                timesDone(s.exercise) > 0
                                    ? 'done ${timesDone(s.exercise)}×'
                                    : 'new',
                                textAlign: TextAlign.end,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (s.alternatives.isNotEmpty)
                          Text(
                            'or: ${s.alternatives.join(' · ')}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            const SizedBox(height: Space.s),
            active
                ? OutlinedButton.icon(
                    onPressed: null,
                    icon: const Icon(Icons.check),
                    label: const Text('Your current program'),
                  )
                : FilledButton(
                    onPressed: () => _use(context, rotation.map((r) => r.name)),
                    child: Text('Use ${p.name}'),
                  ),
          ],
        ),
      ),
    );
  }

  Future<void> _use(BuildContext context, Iterable<String> current) async {
    final p = widget.program;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Switch to ${p.name}?'),
        content: Text(
          '${current.isEmpty ? 'This' : 'Your current rotation (${current.join(' → ')}) is taken out of rotation but kept, and this'} '
          'becomes your plan: ${p.days.map((d) => d.name).join(' → ')}. '
          'Your logged workouts don\'t change, and targets use your past '
          'numbers for these exercises. You can edit any routine afterwards.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Switch'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref
        .read(trainingRepositoryProvider)
        .applyProgram(p, resolve: ref.read(exerciseResolverProvider));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${p.name} is your plan — Today shows the next day'),
      ),
    );
    context.pop();
  }
}
