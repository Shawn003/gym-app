import '../../../core/database/enums.dart';
import 'models.dart';

/// Weekly hard sets per muscle group, checked against the ~10–20 sets/week
/// range that most hypertrophy/strength-retention evidence supports. Pure.
///
/// A working set counts 1 for each PRIMARY muscle group it trains and 0.5
/// for each secondary one. Warm-ups don't count.

enum TrainingMuscle {
  chest,
  back,
  shoulders,
  biceps,
  triceps,
  quads,
  hamstrings,
  glutes,
  calves,
}

extension TrainingMuscleLabel on TrainingMuscle {
  String get label => switch (this) {
    TrainingMuscle.chest => 'Chest',
    TrainingMuscle.back => 'Back',
    TrainingMuscle.shoulders => 'Shoulders',
    TrainingMuscle.biceps => 'Biceps',
    TrainingMuscle.triceps => 'Triceps',
    TrainingMuscle.quads => 'Quads',
    TrainingMuscle.hamstrings => 'Hamstrings',
    TrainingMuscle.glutes => 'Glutes',
    TrainingMuscle.calves => 'Calves',
  };
}

TrainingMuscle? trainingMuscleOf(Muscle m) => switch (m) {
  Muscle.chest => TrainingMuscle.chest,
  Muscle.upperBack || Muscle.lats || Muscle.traps => TrainingMuscle.back,
  Muscle.frontDelts ||
  Muscle.sideDelts ||
  Muscle.rearDelts => TrainingMuscle.shoulders,
  Muscle.biceps => TrainingMuscle.biceps,
  Muscle.triceps => TrainingMuscle.triceps,
  Muscle.quads => TrainingMuscle.quads,
  Muscle.hamstrings => TrainingMuscle.hamstrings,
  Muscle.glutes => TrainingMuscle.glutes,
  Muscle.calves => TrainingMuscle.calves,
  _ => null,
};

const weeklySetsLow = 10.0;
const weeklySetsHigh = 20.0;

enum VolumeStatus { low, ok, high }

class MuscleVolume {
  const MuscleVolume(this.muscle, this.setsPerWeek, this.weeks);
  final TrainingMuscle muscle;

  /// Average hard sets per week over [weeks] weeks.
  final double setsPerWeek;
  final int weeks;

  VolumeStatus get status => setsPerWeek < weeklySetsLow
      ? VolumeStatus.low
      : setsPerWeek > weeklySetsHigh
      ? VolumeStatus.high
      : VolumeStatus.ok;

  /// "Far" outside the range — worth a warning, not just a note.
  bool get isFar =>
      setsPerWeek < weeklySetsLow * 0.6 || setsPerWeek > weeklySetsHigh * 1.3;

  String get reason {
    final n = setsPerWeek.toStringAsFixed(setsPerWeek < 10 ? 1 : 0);
    final avg = weeks > 1 ? 'avg of last $weeks weeks' : 'last 7 days';
    return switch (status) {
      VolumeStatus.low =>
        '$n hard sets/week ($avg) — below the ~10–20 that keeps muscle '
            'growing or maintained.',
      VolumeStatus.high =>
        '$n hard sets/week ($avg) — above ~20; in a deficit, extra sets '
            'mostly add fatigue.',
      VolumeStatus.ok => '$n hard sets/week ($avg) — in the 10–20 range.',
    };
  }
}

/// Average weekly hard sets per muscle over the [weeks] weeks before [now]
/// (fewer if your history is shorter). Muscles never trained show 0.
List<MuscleVolume> weeklyHardSets({
  required List<SessionRecord> sessions,
  required Map<int, ExerciseInfo> exercises,
  required DateTime now,
  int weeks = 4,
}) {
  final since = now.subtract(Duration(days: 7 * weeks));
  final inWindow = [
    for (final s in sessions)
      if (s.date.isAfter(since) && !s.date.isAfter(now)) s,
  ];
  // Don't average over weeks before the first logged session in the window.
  var effectiveWeeks = weeks;
  if (inWindow.isNotEmpty) {
    final first = inWindow
        .map((s) => s.date)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final spanDays = now.difference(first).inDays + 1;
    effectiveWeeks = (spanDays / 7).ceil().clamp(1, weeks);
  }

  final totals = {for (final m in TrainingMuscle.values) m: 0.0};
  for (final s in inWindow) {
    for (final perf in s.exercises) {
      final info = exercises[perf.exerciseId];
      if (info == null) continue;
      final hard = perf.workingSets.length;
      if (hard == 0) continue;
      final primary = {
        for (final m in info.primaryMuscles) ?trainingMuscleOf(m),
      };
      final secondary = {
        for (final m in info.secondaryMuscles) ?trainingMuscleOf(m),
      }..removeAll(primary);
      for (final m in primary) {
        totals[m] = totals[m]! + hard;
      }
      for (final m in secondary) {
        totals[m] = totals[m]! + hard * 0.5;
      }
    }
  }
  return [
    for (final m in TrainingMuscle.values)
      MuscleVolume(m, totals[m]! / effectiveWeeks, effectiveWeeks),
  ];
}
