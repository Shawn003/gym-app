import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/reason_text.dart';
import '../../../core/widgets/section_card.dart';
import '../../activity/presentation/activity_providers.dart';
import '../../body/presentation/body_providers.dart';
import '../../nutrition/domain/nutrition_totals.dart';
import '../../nutrition/presentation/nutrition_providers.dart';
import '../../onboarding/presentation/onboarding_providers.dart';
import '../../onboarding/presentation/welcome_screen.dart';
import '../../training/domain/rotation.dart';
import '../../training/presentation/training_providers.dart';
import '../../training/presentation/widgets/next_workout_card.dart';
import '../domain/day_summary.dart';
import 'today_providers.dart';
import 'widgets/activity_card.dart';
import 'widgets/checkin_card.dart';
import 'widgets/food_today_card.dart';

/// Today: your whole day on one screen, top to bottom — weigh-in, workout,
/// food, and a summary once all three are done.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    // Brand-new users (no workouts, routines or profile) get the welcome.
    if (ref.watch(isNewUserProvider).valueOrNull ?? false) {
      return const WelcomeScreen();
    }
    final trained = ref.watch(todaySessionsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Today'),
            Text(
              DateFormat('EEEE, d MMMM').format(DateTime.now()),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.page,
          Space.s,
          Space.page,
          Space.xxl,
        ),
        children: [
          const _DaySummaryCard(),
          const CheckInCard(),
          const SizedBox(height: Space.section),
          if (trained.isEmpty) const NextWorkoutCard() else const _DoneCard(),
          const SizedBox(height: Space.section),
          const FoodTodayCard(),
          const SizedBox(height: Space.section),
          const ActivityCard(),
        ],
      ),
    );
  }
}

/// Shown instead of the recommendation once you've trained today.
class _DoneCard extends ConsumerWidget {
  const _DoneCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(todaySessionsProvider).first;
    final routines = ref.watch(routinePlansProvider).valueOrNull ?? const [];
    final infos = ref.watch(exerciseInfoProvider);
    final routine = routineOf(s, rotationOf(routines), exercises: infos);
    final working = s.exercises.fold(0, (n, e) => n + e.workingSets.length);
    final volume = s.exercises.fold(
      0.0,
      (v, e) => v + e.workingSets.fold(0.0, (w, x) => w + x.weight * x.reps),
    );
    final next = ref.watch(nextWorkoutProvider);
    final theme = Theme.of(context);
    return SectionCard(
      icon: Icons.check_circle,
      title: '${routine?.name ?? 'Workout'} done ✓',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${s.exercises.length} exercises · $working working sets · '
            '${volume.round()} kg total volume',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: Space.xs),
          Text(
            [
              for (final e in s.exercises) infos[e.exerciseId]?.name,
            ].whereType<String>().join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (next.routine != null) ...[
            const SizedBox(height: Space.s),
            ReasonText(
              'Next time: ${next.routine!.name}. Rest, eat your '
              'protein, sleep — that\'s when you recover.',
            ),
          ],
        ],
      ),
    );
  }
}

/// Appears once weight, workout (or a rest day) and food are all logged.
class _DaySummaryCard extends ConsumerWidget {
  const _DaySummaryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trend = ref.watch(weightTrendProvider);
    final trained = ref.watch(todaySessionsProvider);
    final next = ref.watch(nextWorkoutProvider);
    final entries = ref.watch(todayEntriesProvider).valueOrNull ?? const [];
    final targets = ref.watch(todayTargetsProvider);
    final restDay = trained.isEmpty && next.restDay;
    final complete =
        trend.today != null &&
        entries.isNotEmpty &&
        (trained.isNotEmpty || restDay);
    if (!complete) return const SizedBox.shrink();

    final routines = ref.watch(routinePlansProvider).valueOrNull ?? const [];
    final done = trained.isEmpty
        ? null
        : routineOf(
                trained.first,
                rotationOf(routines),
                exercises: ref.watch(exerciseInfoProvider),
              )?.name ??
              'Workout';
    final totals = sumEntries(entries);
    final summary = summarizeDay(
      caloriesEaten: totals.calories,
      caloriesComplete: !anyUnknownCalories(entries),
      calorieTarget: targets?.calories,
      proteinEaten: totals.proteinG,
      proteinTarget: targets?.proteinG,
      workoutDone: done,
      workingSets: trained.fold(
        0,
        (n, s) => n + s.exercises.fold(0, (m, e) => m + e.workingSets.length),
      ),
      restDay: restDay,
      nextRoutine: next.routine?.name,
      weightToday: trend.today,
      average7: trend.average7,
      steps: ref.watch(stepsWeekProvider).today,
      stepsTarget: ref.watch(stepsTargetProvider),
    );
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.section),
      child: SectionCard(
        icon: Icons.nights_stay_outlined,
        title: 'Your day',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              summary.headline,
              style: theme.textTheme.titleSmall?.copyWith(
                color: StatusColors.of(context).good,
              ),
            ),
            const SizedBox(height: Space.s),
            for (final l in summary.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.xs),
                child: Text('• $l', style: theme.textTheme.bodyMedium),
              ),
          ],
        ),
      ),
    );
  }
}
