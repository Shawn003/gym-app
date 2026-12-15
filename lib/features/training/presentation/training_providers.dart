import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../body/presentation/body_providers.dart';
import '../../exercises/presentation/exercise_providers.dart';
import '../../sessions/presentation/session_providers.dart';
import '../data/training_repository.dart';
import '../domain/exercise_class.dart';
import '../domain/models.dart';
import '../domain/progression.dart';
import '../domain/rotation.dart';
import '../domain/routine_drafter.dart';
import '../domain/variety.dart';
import '../domain/weekly_sets.dart';
import '../../../core/utils/current_day.dart';

final trainingRepositoryProvider = Provider<TrainingRepository>((ref) {
  return TrainingRepository(ref.watch(appDatabaseProvider));
});

/// Finished workouts as engine inputs, oldest first.
final sessionRecordsProvider = StreamProvider<List<SessionRecord>>((ref) {
  return ref.watch(trainingRepositoryProvider).watchCompletedRecords();
});

final routinePlansProvider = StreamProvider<List<RoutinePlan>>((ref) {
  return ref.watch(trainingRepositoryProvider).watchRoutinePlans();
});

final exerciseInfoProvider = Provider<Map<int, ExerciseInfo>>((ref) {
  final all = ref.watch(allExercisesProvider).valueOrNull ?? const [];
  return {for (final e in all) e.id: exerciseInfoOf(e)};
});

final progressionSettingsProvider = Provider<ProgressionSettings>((ref) {
  return settingsFrom(ref.watch(profileProvider).valueOrNull);
});

List<SessionRecord> _records(Ref ref) =>
    ref.watch(sessionRecordsProvider).valueOrNull ?? const [];

/// What to train next (or rest), with the reason.
final nextWorkoutProvider = Provider<NextWorkout>((ref) {
  ref.watch(currentDayProvider); // recompute when the date changes
  return nextWorkout(
    completed: _records(ref),
    routines: ref.watch(routinePlansProvider).valueOrNull ?? const [],
    now: DateTime.now(),
    exercises: ref.watch(exerciseInfoProvider),
  );
});

/// One planned exercise with its recommended target.
class PlannedExercise {
  const PlannedExercise({
    required this.exercise,
    required this.item,
    required this.target,
    this.switchedFrom,
  });
  final ExerciseInfo exercise;
  final RoutineItemPlan item;
  final ExerciseTarget target;

  /// Set when variety swapped this slot today (the usual exercise).
  final ExerciseInfo? switchedFrom;
}

/// Targets for every exercise in a routine.
final routineTargetsProvider = Provider.family<List<PlannedExercise>, int>((
  ref,
  routineId,
) {
  final routines = ref.watch(routinePlansProvider).valueOrNull ?? const [];
  final routine = routines.where((r) => r.id == routineId).firstOrNull;
  if (routine == null) return const [];
  final infos = ref.watch(exerciseInfoProvider);
  final settings = ref.watch(progressionSettingsProvider);
  final history = _records(ref);
  return [
    for (final (:item, :switchedFrom) in nextSessionItems(routine, history))
      if (infos[item.exerciseId] case final info?)
        PlannedExercise(
          exercise: info,
          item: item,
          switchedFrom: switchedFrom == null ? null : infos[switchedFrom],
          target: targetFor(
            exercise: info,
            plan: item,
            history: history,
            settings: settings,
          ),
        ),
  ];
});

/// Weekly hard sets per muscle (avg of the last 4 weeks).
final weeklyVolumeProvider = Provider<List<MuscleVolume>>((ref) {
  ref.watch(currentDayProvider); // recompute when the date changes
  return weeklyHardSets(
    sessions: _records(ref),
    exercises: ref.watch(exerciseInfoProvider),
    now: DateTime.now(),
  );
});

/// Volume warnings worth showing next to a routine: muscles it trains that
/// are far outside 10–20 sets/week.
final routineVolumeWarningsProvider = Provider.family<List<MuscleVolume>, int>((
  ref,
  routineId,
) {
  final planned = ref.watch(routineTargetsProvider(routineId));
  final trained = <TrainingMuscle>{
    for (final p in planned)
      for (final m in p.exercise.primaryMuscles) ?trainingMuscleOf(m),
  };
  return [
    for (final v in ref.watch(weeklyVolumeProvider))
      if (trained.contains(v.muscle) && v.isFar) v,
  ];
});

/// Push/Pull/Legs drafted from your history (for the draft screen).
final routineDraftsProvider = Provider<List<DraftRoutine>>((ref) {
  return draftPplRoutines(
    sessions: _records(ref),
    exercises: ref.watch(exerciseInfoProvider),
  );
});

typedef SessionExerciseKey = ({int sessionId, int exerciseId});

/// The target for an exercise inside a workout. Uses the routine's plan when
/// the workout was started from one that includes it; otherwise a plan
/// inferred from your history (your usual sets and rep range).
final sessionTargetProvider =
    Provider.family<ExerciseTarget?, SessionExerciseKey>((ref, key) {
      final info = ref.watch(exerciseInfoProvider)[key.exerciseId];
      if (info == null) return null;
      final session = ref.watch(sessionProvider(key.sessionId)).valueOrNull;
      final history = [
        for (final s in _records(ref))
          if (s.id != key.sessionId) s,
      ];

      RoutineItemPlan? plan;
      final templateId = session?.templateId;
      if (templateId != null) {
        final routines =
            ref.watch(routinePlansProvider).valueOrNull ?? const [];
        final routine = routines.where((r) => r.id == templateId).firstOrNull;
        // The slot this exercise fills — as the main pick or an alternative.
        final slot = routine?.items
            .where((i) => i.options.contains(key.exerciseId))
            .firstOrNull;
        if (slot != null) {
          plan = RoutineItemPlan(
            exerciseId: key.exerciseId,
            targetSets: slot.targetSets,
            repMin: slot.repMin,
            repMax: slot.repMax,
            restSec: slot.restSec,
            incrementKg: slot.incrementKg,
          );
        }
      }
      plan ??= _inferredPlan(info, history);
      return targetFor(
        exercise: info,
        plan: plan,
        history: history,
        settings: ref.watch(progressionSettingsProvider),
      );
    });

RoutineItemPlan _inferredPlan(ExerciseInfo info, List<SessionRecord> history) {
  final past = workingHistory(history, info.id).take(3).toList();
  final range = repRangeFor(info, [
    for (final p in past)
      for (final s in p.sets) s.reps,
  ]);
  final sets = past.isEmpty ? 3 : past.first.sets.length.clamp(1, 6);
  return RoutineItemPlan(
    exerciseId: info.id,
    targetSets: sets,
    repMin: range.repMin,
    repMax: range.repMax,
    restSec: range.restSec,
  );
}

/// Exercises to swap a stalled lift for.
final swapOptionsProvider = Provider.family<List<ExerciseInfo>, int>((
  ref,
  exerciseId,
) {
  final infos = ref.watch(exerciseInfoProvider);
  final info = infos[exerciseId];
  if (info == null) return const [];
  return swapCandidates(
    info,
    infos.values.toList(),
    timesUsed: ref.watch(exerciseUsageProvider).valueOrNull ?? const {},
  );
});

/// Workouts finished today (newest first).
final todaySessionsProvider = Provider<List<SessionRecord>>((ref) {
  final now = ref.watch(currentDayProvider);
  return [
    for (final s in _records(ref).reversed)
      if (s.date.year == now.year &&
          s.date.month == now.month &&
          s.date.day == now.day)
        s,
  ];
});

/// Name → exercise id for applying programs: your existing exercise of that
/// name (custom ones too — e.g. your own "Cable Kickback Triceps"), else a
/// picture-library entry saved as a new exercise. Null if neither exists.
final exerciseResolverProvider = Provider<Future<int?> Function(String name)>((
  ref,
) {
  final saved = ref.watch(allExercisesProvider).valueOrNull ?? const [];
  final dataset = ref.watch(trainingDatasetProvider);
  final links = ref.watch(exerciseLinkServiceProvider);
  return (name) async {
    final matches = saved.where((e) => e.name == name).toList()
      ..sort((a, b) => (a.isCustom ? 1 : 0).compareTo(b.isCustom ? 1 : 0));
    if (matches.isNotEmpty) return matches.first.id;
    for (final d in dataset) {
      if (d.name == name) return links.ensureExercise(d);
    }
    return null;
  };
});

/// The routine slot's alternatives for an exercise in a session (empty if the
/// workout isn't from a routine) — offered first when swapping.
final slotAlternativesProvider =
    Provider.family<List<ExerciseInfo>, SessionExerciseKey>((ref, key) {
      final templateId = ref
          .watch(sessionProvider(key.sessionId))
          .valueOrNull
          ?.templateId;
      if (templateId == null) return const [];
      final routines = ref.watch(routinePlansProvider).valueOrNull ?? const [];
      final slot = routines
          .where((r) => r.id == templateId)
          .firstOrNull
          ?.items
          .where((i) => i.options.contains(key.exerciseId))
          .firstOrNull;
      final infos = ref.watch(exerciseInfoProvider);
      return [
        for (final id in slot?.options ?? const <int>[])
          if (id != key.exerciseId) ?infos[id],
      ];
    });
