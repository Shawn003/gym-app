import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/enums.dart';
import '../../../core/units/unit_system.dart';
import '../../../core/utils/enum_label.dart';
import '../../sessions/domain/session_logic.dart';
import '../../sessions/presentation/session_providers.dart';
import '../../sessions/presentation/widgets/exercise_log_card.dart';
import 'history_providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/section_card.dart';

/// Read-only view of a finished workout, with a summary header.
class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final session = ref.watch(sessionProvider(sessionId)).valueOrNull;
    final items = ref.watch(sessionItemsProvider(sessionId)).valueOrNull ?? [];
    final sets = ref.watch(sessionSetsProvider(sessionId)).valueOrNull ?? [];
    final unit = session?.unitSnapshot ?? Unit.kg;

    final workingSets = sets.where((s) => !s.isWarmup).length;
    final volume = workingVolume(sets);
    final duration = (session?.endedAt != null)
        ? session!.endedAt!.difference(session.startedAt)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          session == null
              ? 'Workout'
              : DateFormat.yMMMEd().format(session.startedAt),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'delete') _confirmDelete(context, ref);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'delete', child: Text('Delete workout')),
            ],
          ),
        ],
      ),
      floatingActionButton: session == null
          ? null
          : FloatingActionButton.extended(
              // Re-opens the full logging screen so sets can be added/edited.
              onPressed: () async {
                await context.push('/session/$sessionId');
                // Refresh the summary/sets on return.
                ref.invalidate(sessionSetsProvider(sessionId));
                ref.invalidate(sessionItemsProvider(sessionId));
              },
              icon: const Icon(Icons.edit),
              label: const Text('Edit / add sets'),
            ),
      body: session == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.m,
                Space.m,
                Space.m,
                Space.xxl * 3,
              ),
              children: [
                if (workingSets == 0)
                  Card(
                    color: theme.colorScheme.secondaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(Space.l),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: theme.colorScheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: Space.m),
                          Expanded(
                            child: Text(
                              'No sets logged yet. Tap “Edit / add sets” to record '
                              'weight × reps for each exercise.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSecondaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                SectionCard(
                  child: Row(
                    children: [
                      _Stat(label: 'Exercises', value: '${items.length}'),
                      _Stat(label: 'Working sets', value: '$workingSets'),
                      _Stat(
                        label: 'Volume',
                        value: '${_fmt(volume)} ${unit.label}',
                      ),
                      if (duration != null)
                        _Stat(label: 'Duration', value: _dur(duration)),
                    ],
                  ),
                ),
                if (session.bodyweightSnapshot != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.xs,
                      Space.s,
                      Space.xs,
                      0,
                    ),
                    child: Text(
                      'Bodyweight: ${session.bodyweightSnapshot} ${unit.label}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  ),
                const SizedBox(height: Space.s),
                for (final v in items)
                  _ReadOnlyExercise(
                    name: v.exercise.name,
                    muscles: v.exercise.primaryMuscles
                        .map((m) => m.label)
                        .join(', '),
                    sessionItemId: v.item.id,
                    unit: unit,
                  ),
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(Space.xl),
                    child: Center(
                      child: Text(
                        'No exercises were logged.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  String _dur(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete workout?'),
        content: const Text('This session and its sets will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(sessionRepositoryProvider).deleteSession(sessionId);
    if (context.mounted) context.pop();
  }
}

class _ReadOnlyExercise extends ConsumerWidget {
  const _ReadOnlyExercise({
    required this.name,
    required this.muscles,
    required this.sessionItemId,
    required this.unit,
  });

  final String name;
  final String muscles;
  final int sessionItemId;
  final Unit unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sets = ref.watch(setsProvider(sessionItemId)).valueOrNull ?? [];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: SectionCard(
        icon: Icons.fitness_center,
        title: name,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              muscles,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
            const SizedBox(height: Space.s),
            for (final s in sets)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.xxs),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text(
                        '${s.setNumber}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ),
                    Text(
                      '${formatWeight(s.weight)} ${unit.label} × ${s.reps}',
                      style: theme.textTheme.bodyLarge,
                    ),
                    if (s.isWarmup)
                      Padding(
                        padding: const EdgeInsets.only(left: Space.s),
                        child: Text(
                          'warm-up',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}
