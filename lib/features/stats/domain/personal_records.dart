import '../../../core/utils/one_rep_max.dart';
import 'logged_set.dart';

/// A single set that holds a record, plus its computed e1RM and when it happened.
class PrEntry {
  const PrEntry({
    required this.weight,
    required this.reps,
    required this.date,
    required this.e1rm,
  });

  final double weight;
  final int reps;
  final DateTime date;
  final double e1rm;

  factory PrEntry.of(LoggedSet s) => PrEntry(
    weight: s.weight,
    reps: s.reps,
    date: s.date,
    e1rm: epleyOneRepMax(s.weight, s.reps),
  );
}

/// Derived personal records for one exercise (recomputed from sets, per the
/// "PRs are never stored" data rule).
class ExercisePrs {
  const ExercisePrs({
    required this.exerciseId,
    required this.exerciseName,
    required this.totalSets,
    required this.bestE1rm,
    required this.heaviest,
    required this.mostReps,
    required this.bestSetVolume,
  });

  final int exerciseId;
  final String exerciseName;
  final int totalSets;
  final PrEntry bestE1rm;
  final PrEntry heaviest;
  final PrEntry mostReps;
  final PrEntry bestSetVolume;
}

/// Computes PRs per exercise from all logged sets. Warm-ups and empty sets are
/// ignored. Result is sorted by exercise name. Pure — no I/O.
List<ExercisePrs> computeAllPrs(List<LoggedSet> sets) {
  final byExercise = <int, List<LoggedSet>>{};
  for (final s in sets) {
    if (s.isWarmup) continue;
    if (s.weight <= 0 || s.reps <= 0) continue;
    byExercise.putIfAbsent(s.exerciseId, () => []).add(s);
  }

  final result = <ExercisePrs>[];
  byExercise.forEach((id, list) {
    final bestE1rm = list.reduce(
      (a, b) =>
          epleyOneRepMax(a.weight, a.reps) >= epleyOneRepMax(b.weight, b.reps)
          ? a
          : b,
    );
    final heaviest = list.reduce(
      (a, b) =>
          a.weight > b.weight || (a.weight == b.weight && a.reps >= b.reps)
          ? a
          : b,
    );
    final mostReps = list.reduce((a, b) => a.reps >= b.reps ? a : b);
    final bestVolume = list.reduce((a, b) => a.volume >= b.volume ? a : b);

    result.add(
      ExercisePrs(
        exerciseId: id,
        exerciseName: list.first.exerciseName,
        totalSets: list.length,
        bestE1rm: PrEntry.of(bestE1rm),
        heaviest: PrEntry.of(heaviest),
        mostReps: PrEntry.of(mostReps),
        bestSetVolume: PrEntry.of(bestVolume),
      ),
    );
  });

  result.sort((a, b) => a.exerciseName.compareTo(b.exerciseName));
  return result;
}
