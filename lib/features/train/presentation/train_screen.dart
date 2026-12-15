import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_card.dart';
import '../../sessions/presentation/start_workout.dart';
import '../../templates/presentation/template_providers.dart';
import '../../training/presentation/widgets/next_workout_card.dart';

/// Train tab: start a workout, your routines, and the exercise library.
class TrainScreen extends ConsumerWidget {
  const TrainScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    // Rotation first (in order), then routines not in the rotation.
    final routines = [...?ref.watch(templateSummariesProvider).valueOrNull]
      ..sort((a, b) {
        final ra = a.template.rotationIndex ?? 1 << 20;
        final rb = b.template.rotationIndex ?? 1 << 20;
        return ra != rb
            ? ra.compareTo(rb)
            : a.template.name.compareTo(b.template.name);
      });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Train'),
        actions: [
          IconButton(
            tooltip: 'Exercise library',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => context.push('/exercises'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.page,
          Space.s,
          Space.page,
          Space.xxl,
        ),
        children: [
          const NextWorkoutCard(),
          const SizedBox(height: Space.section),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => startWorkout(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('Empty workout'),
                ),
              ),
              const SizedBox(width: Space.m),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(Tap.button),
                  ),
                  onPressed: () => context.push('/start'),
                  icon: const Icon(Icons.history),
                  label: const Text('Log past day'),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.xl),
          Row(
            children: [
              Expanded(
                child: Text('Routines', style: theme.textTheme.titleLarge),
              ),
              TextButton.icon(
                onPressed: () => context.push('/templates'),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Manage & order'),
              ),
            ],
          ),
          const SizedBox(height: Space.s),
          if (routines.isEmpty)
            SectionCard(
              child: EmptyState(
                compact: true,
                icon: Icons.list_alt,
                title: 'No routines yet',
                message:
                    'A routine is a saved list of exercises — e.g. Push, '
                    'Pull, Legs — so starting a workout is one tap.',
                actionLabel: 'Set up routines',
                onAction: () => context.push('/templates'),
              ),
            )
          else
            for (final r in routines) ...[
              SectionCard(
                onTap: () => context.push('/templates/${r.template.id}'),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.template.name,
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            '${r.itemCount} exercise'
                            '${r.itemCount == 1 ? '' : 's'}'
                            '${r.template.rotationIndex == null ? ' · not in rotation' : ' · #${r.template.rotationIndex! + 1} in rotation'}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(96, Tap.min),
                      ),
                      onPressed: r.itemCount == 0
                          ? null
                          : () => startWorkout(
                              context,
                              ref,
                              templateId: r.template.id,
                            ),
                      child: const Text('Start'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.m),
            ],
          const SizedBox(height: Space.l),
          SectionCard(
            icon: Icons.library_books_outlined,
            title: 'Programs',
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/templates/programs'),
            child: Text(
              'Ready-made fat-loss plans: Upper/Lower (4 days), Full Body '
              '(3 days), Push/Pull/Legs (6 days).',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: Space.section),
          SectionCard(
            icon: Icons.auto_stories_outlined,
            title: 'Program library',
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/library'),
            child: Text(
              'Browse 8 well-known programs (PHUL, PHAT, Reddit PPL, Arnold…) '
              'and take exercises or whole days into your routines.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: Space.section),
          SectionCard(
            icon: Icons.menu_book_outlined,
            title: 'Exercise library',
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/exercises'),
            child: Text(
              'Pictures, target muscles, how-to steps and your history for '
              '~800 exercises.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
