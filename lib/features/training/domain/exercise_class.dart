import '../../../core/database/enums.dart';
import 'models.dart';

/// Lower-body muscles (for picking the lower-compound weight jump).
const lowerBodyMuscles = {
  Muscle.quads,
  Muscle.hamstrings,
  Muscle.glutes,
  Muscle.calves,
  Muscle.adductors,
  Muscle.abductors,
  Muscle.hipFlexors,
};

/// Compound (multi-joint) or isolation. Uses the picture library's label
/// when linked; otherwise infers it from the movement pattern.
bool isCompound(ExerciseInfo e) => switch (e.mechanic) {
  Mechanic.compound => true,
  Mechanic.isolation => false,
  null =>
    e.movementPattern != MovementPattern.isolation &&
        e.movementPattern != MovementPattern.core,
};

/// Mostly a lower-body exercise?
bool isLowerBody(ExerciseInfo e) =>
    e.primaryMuscles.isNotEmpty &&
    e.primaryMuscles.where(lowerBodyMuscles.contains).length * 2 >=
        e.primaryMuscles.length;

bool isDumbbell(ExerciseInfo e) =>
    e.equipment == Equipment.dumbbell || e.equipment == Equipment.kettlebell;

/// The smallest sensible weight jump for this exercise.
double incrementFor(ExerciseInfo e, ProgressionSettings s, {double? override}) {
  if (override != null && override > 0) return override;
  if (isDumbbell(e)) return s.incDumbbell;
  if (!isCompound(e)) return s.incIsolation;
  return isLowerBody(e) ? s.incLowerCompound : s.incUpperCompound;
}

/// Short human label for the increment rule, used in reasons.
String incrementRuleLabel(ExerciseInfo e) {
  if (isDumbbell(e)) return 'dumbbell';
  if (!isCompound(e)) return 'isolation';
  return isLowerBody(e) ? 'lower-body compound' : 'upper-body compound';
}

/// Default rep range + rest for a new routine slot: compounds 6–10 with
/// longer rest, isolation 10–15 with shorter rest.
({int repMin, int repMax, int restSec}) defaultTargetsFor(ExerciseInfo e) =>
    isCompound(e)
    ? (repMin: 6, repMax: 10, restSec: 150)
    : (repMin: 10, repMax: 15, restSec: 90);

/// Standard rep ranges, low to high.
const repRanges = [(5, 8), (6, 10), (8, 12), (10, 15), (12, 20)];

/// A rep range that fits how you actually train this exercise: the default
/// for its type (compound 6–10, isolation 10–15) unless your usual reps
/// ([recentReps], working sets from recent sessions) sit outside it — then
/// the standard range that has your usual reps in its lower-middle, so
/// there's room to add reps before adding weight.
({int repMin, int repMax, int restSec, String? why}) repRangeFor(
  ExerciseInfo e,
  List<int> recentReps,
) {
  final d = defaultTargetsFor(e);
  if (recentReps.isEmpty) {
    return (repMin: d.repMin, repMax: d.repMax, restSec: d.restSec, why: null);
  }
  final sorted = [...recentReps]..sort();
  final median = sorted[sorted.length ~/ 2];
  bool fits(int lo, int hi) => median >= lo && median <= hi - 2;
  if (fits(d.repMin, d.repMax)) {
    return (repMin: d.repMin, repMax: d.repMax, restSec: d.restSec, why: null);
  }
  for (final (lo, hi) in repRanges) {
    if (fits(lo, hi)) {
      return (
        repMin: lo,
        repMax: hi,
        restSec: d.restSec,
        why: 'you usually do ~$median reps',
      );
    }
  }
  final (lo, hi) = median < repRanges.first.$1
      ? repRanges.first
      : repRanges.last;
  return (
    repMin: lo,
    repMax: hi,
    restSec: d.restSec,
    why: 'you usually do ~$median reps',
  );
}

/// Rounds to the nearest multiple of [step] (e.g. plates / dumbbell jumps).
double roundTo(double value, double step) {
  if (step <= 0) return value;
  return (value / step).round() * step;
}

/// "80", "82.5" — no trailing ".0".
String fmtKg(double v) {
  final r = (v * 100).round() / 100;
  return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
}
