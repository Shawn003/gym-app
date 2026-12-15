import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/reason_text.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../sessions/presentation/session_providers.dart';
import '../../../sessions/domain/superset.dart';
import '../../../sessions/presentation/start_workout.dart';
import '../../../sessions/presentation/widgets/exercise_log_card.dart'
    show SupersetBadge;
import '../../domain/progression.dart';
import '../../domain/weekly_sets.dart';
import '../training_providers.dart';

/// Today's recommended session: which routine, why, every exercise's target,
/// volume warnings, and a Start button. Or a rest day, with the reason.
class NextWorkoutCard extends ConsumerStatefulWidget {
  const NextWorkoutCard({super.key, this.maxExercises = 8});

  final int maxExercises;

  @override
  ConsumerState<NextWorkoutCard> createState() => _NextWorkoutCardState();
}

class _NextWorkoutCardState extends ConsumerState<NextWorkoutCard> {
  bool _trainAnyway = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final next = ref.watch(nextWorkoutProvider);
    final active = ref.watch(activeSessionProvider).valueOrNull;
    final hasHistory =
        (ref.watch(sessionRecordsProvider).valueOrNull ?? const []).isNotEmpty;
    final routine = next.routine;

    if (active != null) {
      final routines = ref.watch(routinePlansProvider).valueOrNull ?? const [];
      final name = routines
          .where((r) => r.id == active.templateId)
          .firstOrNull
          ?.name;
      final mins = DateTime.now().difference(active.createdAt).inMinutes;
      return SectionCard(
        icon: Icons.play_circle_outline,
        title: name == null ? 'Workout in progress' : '$name in progress',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReasonText(
              'Started $mins min ago. Tap Finish in the workout '
              'when you\'re done — the next workout updates then.',
            ),
            const SizedBox(height: Space.m),
            FilledButton.icon(
              onPressed: () => startWorkout(context, ref),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Resume workout'),
            ),
          ],
        ),
      );
    }

    if (routine == null) {
      return SectionCard(
        icon: Icons.fitness_center,
        title: 'Today\'s workout',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EmptyState(
              compact: true,
              icon: Icons.auto_awesome,
              title: 'Pick your plan',
              message:
                  'Choose a ready-made fat-loss program (Upper/Lower, '
                  'Full Body or Push/Pull/Legs)'
                  '${hasHistory ? ', or let me build one from the workouts you\'ve logged' : ''}. '
                  'Then this card tells you what to train each day.',
              actionLabel: 'See programs',
              onAction: () => context.push('/templates/programs'),
            ),
            if (hasHistory)
              TextButton(
                onPressed: () => context.push('/templates/draft'),
                child: const Text('Or draft from my history'),
              ),
          ],
        ),
      );
    }

    final planned = ref.watch(routineTargetsProvider(routine.id));
    final slots = supersetSlots([
      for (final p in planned) p.item.supersetGroup,
    ]);
    final warnings = ref.watch(routineVolumeWarningsProvider(routine.id));
    final status = StatusColors.of(context);
    final resting = next.restDay && !_trainAnyway && active == null;

    return SectionCard(
      icon: resting ? Icons.bedtime_outlined : Icons.fitness_center,
      title: resting ? 'Rest day' : 'Next: ${routine.name}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReasonText(resting ? next.restReason! : next.reason),
          if (resting) ...[
            const SizedBox(height: Space.s),
            ReasonText('When you\'re back: ${routine.name}. ${next.reason}'),
            const SizedBox(height: Space.m),
            OutlinedButton(
              onPressed: () => setState(() => _trainAnyway = true),
              child: Text('Train ${routine.name} anyway'),
            ),
          ] else ...[
            const SizedBox(height: Space.m),
            for (final (i, p) in planned.take(widget.maxExercises).indexed)
              InkWell(
                borderRadius: BorderRadius.circular(Radii.s),
                onTap: () => showTargetWhy(context, p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s),
                  child: Row(
                    children: [
                      _TrendDot(trend: p.target.trend),
                      const SizedBox(width: Space.s),
                      if (slots[i] case final slot?) ...[
                        SupersetBadge(label: slot.label),
                        const SizedBox(width: Space.s),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.exercise.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium,
                            ),
                            if (p.switchedFrom != null)
                              Text(
                                '↻ switched today · instead of '
                                '${p.switchedFrom!.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: Space.s),
                      Text(
                        p.target.headline,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: p.target.kind == TargetKind.increase
                              ? theme.colorScheme.primary
                              : null,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            if (planned.length > widget.maxExercises)
              ReasonText('+ ${planned.length - widget.maxExercises} more'),
            if (planned.isEmpty)
              const ReasonText(
                'This routine has no exercises yet — add some '
                'in Train → Routines.',
              ),
            for (final w in warnings) ...[
              const SizedBox(height: Space.s),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: status.warn,
                  ),
                  const SizedBox(width: Space.xs),
                  Expanded(
                    child: ReasonText(
                      '${w.muscle.label}: ${w.reason}',
                      color: status.warn,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: Space.m),
            FilledButton.icon(
              onPressed: planned.isEmpty && active == null
                  ? null
                  : () => startWorkout(context, ref, templateId: routine.id),
              icon: Icon(active != null ? Icons.play_arrow : Icons.play_arrow),
              label: Text(
                active != null ? 'Resume workout' : 'Start ${routine.name}',
              ),
            ),
            const SizedBox(height: Space.xs),
            ReasonText(
              'Green dot = progressing or holding steady; amber = stalled. '
              'Tap an exercise above to see why.',
            ),
          ],
        ],
      ),
    );
  }
}

class _TrendDot extends StatelessWidget {
  const _TrendDot({required this.trend});
  final LiftTrend trend;

  @override
  Widget build(BuildContext context) {
    final s = StatusColors.of(context);
    final color = switch (trend) {
      LiftTrend.progressing || LiftTrend.maintained => s.good,
      LiftTrend.stalled || LiftTrend.rebuilding => s.warn,
      LiftTrend.tooEarly => Theme.of(context).colorScheme.outlineVariant,
    };
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

String _trendLabel(LiftTrend t) => switch (t) {
  LiftTrend.progressing => 'Progressing',
  LiftTrend.maintained => 'Holding steady',
  LiftTrend.stalled => 'Stalled',
  LiftTrend.rebuilding => 'Rebuilding after a deload',
  LiftTrend.tooEarly => 'Too early to judge',
};

String _trendMeaning(LiftTrend t) => switch (t) {
  LiftTrend.progressing => 'You set a new best in one of your last 3 sessions.',
  LiftTrend.maintained =>
    'Strength is flat for 3 sessions while you\'re cutting — keeping '
        'your strength is the goal, so this counts as a win.',
  LiftTrend.stalled =>
    'No new best for 3 sessions. Today\'s target backs off so you can '
        'rebuild — or swap it for a similar exercise in the workout.',
  LiftTrend.rebuilding =>
    'It stalled, and you\'ve already lowered the weight. Keep building '
        'back up from here.',
  LiftTrend.tooEarly =>
    'Fewer than 4 sessions logged — the dot turns green or amber once '
        'there\'s enough history.',
};

/// Explains a planned exercise's dot and target: why it's green or amber,
/// what to do today, and what you did last time.
Future<void> showTargetWhy(BuildContext context, PlannedExercise p) {
  final t = p.target;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      Widget label(String text) => Padding(
        padding: const EdgeInsets.only(top: Space.m, bottom: Space.xs),
        child: Text(
          text,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(p.exercise.name, style: theme.textTheme.titleLarge),
              const SizedBox(height: Space.s),
              Row(
                children: [
                  _TrendDot(trend: t.trend),
                  const SizedBox(width: Space.s),
                  Text(_trendLabel(t.trend), style: theme.textTheme.titleSmall),
                ],
              ),
              const SizedBox(height: Space.xs),
              ReasonText(_trendMeaning(t.trend)),
              if (t.trendNote != null) ...[
                const SizedBox(height: Space.xs),
                ReasonText(t.trendNote!),
              ],
              label('Today\'s target'),
              Text(
                t.headline,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: Space.xs),
              ReasonText(t.reason, maxLines: 6),
              if (t.lastTime != null) ...[
                label('Last time'),
                Text(t.lastTime!, style: theme.textTheme.bodyMedium),
              ],
              if (p.switchedFrom != null) ...[
                label('Variety'),
                ReasonText(
                  'Switched in today instead of ${p.switchedFrom!.name}.',
                ),
              ],
              const SizedBox(height: Space.l),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  context.push('/exercises/${p.exercise.id}');
                },
                icon: const Icon(Icons.show_chart),
                label: const Text('How to & full history'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
