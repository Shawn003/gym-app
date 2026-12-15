import 'models.dart';
import 'program_library.dart';
import 'program_templates.dart';
import 'weekly_sets.dart';

/// Planned weekly hard sets per muscle — for comparing programs and
/// previewing library changes against the ~10–20 band. Same counting as the
/// rest of the app: a set counts 1 for each primary muscle, ½ for each
/// secondary. Pure — unit-tested.

typedef WeeklyVolume = Map<TrainingMuscle, double>;

WeeklyVolume _empty() => {for (final m in TrainingMuscle.values) m: 0.0};

void _add(WeeklyVolume into, ExerciseInfo? e, double sets) {
  if (e == null) return;
  final primary = {for (final m in e.primaryMuscles) ?trainingMuscleOf(m)};
  final secondary = {for (final m in e.secondaryMuscles) ?trainingMuscleOf(m)}
    ..removeAll(primary);
  for (final m in primary) {
    into[m] = into[m]! + sets;
  }
  for (final m in secondary) {
    into[m] = into[m]! + sets * 0.5;
  }
}

/// A library program's days are one week, so this is its weekly volume.
WeeklyVolume programWeeklySets(
  LibraryProgram p,
  Map<String, ExerciseInfo> byName,
) {
  final v = _empty();
  for (final d in p.days) {
    for (final s in d.slots) {
      _add(v, byName[s.exercise], s.sets.toDouble());
    }
  }
  return v;
}

/// One day of a library program as routine items (exercise names resolved).
WeeklyVolume dayVolume(ProgramDay day, Map<String, ExerciseInfo> byName) {
  final v = _empty();
  for (final s in day.slots) {
    _add(v, byName[s.exercise], s.sets.toDouble());
  }
  return v;
}

/// Your rotation's weekly volume: one pass through the rotation, scaled to
/// how many sessions you actually do per week.
WeeklyVolume rotationWeeklySets(
  List<RoutinePlan> routines,
  Map<int, ExerciseInfo> byId,
  double sessionsPerWeek,
) {
  final rotation = [
    for (final r in routines)
      if (r.rotationIndex != null) r,
  ];
  final v = _empty();
  if (rotation.isEmpty) return v;
  final scale = sessionsPerWeek / rotation.length;
  for (final r in rotation) {
    for (final i in r.items) {
      _add(v, byId[i.exerciseId], i.targetSets * scale);
    }
  }
  return v;
}

/// Cut-friendly = recoverable on lower calories: ≤5 sessions/week, no muscle
/// above ~22 hard sets/week, and ≤120 hard sets/week in total.
({bool ok, String reason}) cutFriendliness(
  WeeklyVolume weekly,
  int sessionsPerWeek,
) {
  final total = weekly.values.fold(0.0, (a, b) => a + b);
  final top = weekly.entries.reduce((a, b) => a.value >= b.value ? a : b);
  final problems = <String>[
    if (sessionsPerWeek > 5) '$sessionsPerWeek sessions/week',
    if (top.value > 22) '${top.key.label} ${top.value.round()} sets/week',
    if (total > 120) '${total.round()} hard sets/week in total',
  ];
  if (problems.isEmpty) {
    return (
      ok: true,
      reason:
          '${total.round()} hard sets/week, max ${top.value.round()} per '
          'muscle, $sessionsPerWeek sessions — recoverable on lower calories.',
    );
  }
  return (
    ok: false,
    reason: 'High recovery demand for a cut: ${problems.join(', ')}.',
  );
}

// ── Library changes ───────────────────────────────────────────────────────

sealed class LibraryChange {
  const LibraryChange();
}

/// Add [exerciseId] as an alternative in a routine slot (joins its variety
/// cycle).
class AddAlternative extends LibraryChange {
  const AddAlternative(this.routineId, this.itemIndex, this.exerciseId);
  final int routineId;
  final int itemIndex;
  final int exerciseId;
}

/// Replace the exercise in a routine slot (keeps the slot's sets/reps/rest).
class ReplaceExercise extends LibraryChange {
  const ReplaceExercise(this.routineId, this.itemIndex, this.exerciseId);
  final int routineId;
  final int itemIndex;
  final int exerciseId;
}

/// Copy a library day as a new routine.
class CopyDay extends LibraryChange {
  const CopyDay(this.name, this.items, {this.addToRotation = false});
  final String name;
  final List<RoutineItemPlan> items;
  final bool addToRotation;
}

/// Main lifts are each routine's first exercise. Changing one resets its
/// progress tracking, so it needs an explicit confirm.
bool touchesMainLift(LibraryChange c) => switch (c) {
  AddAlternative(:final itemIndex) => itemIndex == 0,
  ReplaceExercise(:final itemIndex) => itemIndex == 0,
  CopyDay() => false,
};

/// The routines as they'd be after [c]. For an added alternative this shows
/// the slot when the alternative comes round in the variety cycle.
List<RoutinePlan> applyForPreview(List<RoutinePlan> routines, LibraryChange c) {
  RoutinePlan swap(RoutinePlan r, int index, int exerciseId) => RoutinePlan(
    id: r.id,
    name: r.name,
    rotationIndex: r.rotationIndex,
    items: [
      for (var i = 0; i < r.items.length; i++)
        i == index
            ? RoutineItemPlan(
                exerciseId: exerciseId,
                targetSets: r.items[i].targetSets,
                repMin: r.items[i].repMin,
                repMax: r.items[i].repMax,
                restSec: r.items[i].restSec,
              )
            : r.items[i],
    ],
  );
  return switch (c) {
    AddAlternative(:final routineId, :final itemIndex, :final exerciseId) ||
    ReplaceExercise(:final routineId, :final itemIndex, :final exerciseId) => [
      for (final r in routines)
        r.id == routineId ? swap(r, itemIndex, exerciseId) : r,
    ],
    CopyDay(:final name, :final items, :final addToRotation) => [
      ...routines,
      RoutinePlan(
        id: -1,
        name: name,
        items: items,
        rotationIndex: addToRotation
            ? routines
                      .map((r) => r.rotationIndex ?? -1)
                      .fold(-1, (a, b) => a > b ? a : b) +
                  1
            : null,
      ),
    ],
  };
}

class ChangePreview {
  const ChangePreview(this.before, this.after, this.warnings);
  final WeeklyVolume before;
  final WeeklyVolume after;

  /// Muscles pushed further outside 10–20 sets/week, with numbers.
  final List<String> warnings;

  /// Muscles whose weekly sets change (by ≥0.5).
  List<TrainingMuscle> get changed => [
    for (final m in TrainingMuscle.values)
      if ((after[m]! - before[m]!).abs() >= 0.5) m,
  ];
}

double _outside(double v) => v < weeklySetsLow
    ? weeklySetsLow - v
    : v > weeklySetsHigh
    ? v - weeklySetsHigh
    : 0;

ChangePreview previewChange({
  required List<RoutinePlan> routines,
  required LibraryChange change,
  required Map<int, ExerciseInfo> byId,
  required double sessionsPerWeek,
}) {
  final before = rotationWeeklySets(routines, byId, sessionsPerWeek);
  final after = rotationWeeklySets(
    applyForPreview(routines, change),
    byId,
    sessionsPerWeek,
  );
  final warnings = <String>[];
  for (final m in TrainingMuscle.values) {
    final b = before[m]!, a = after[m]!;
    if (_outside(a) > _outside(b) + 0.25) {
      warnings.add(
        '${m.label}: ${b.toStringAsFixed(1)} → '
        '${a.toStringAsFixed(1)} sets/week — further '
        '${a > weeklySetsHigh ? 'above 20' : 'below 10'}.',
      );
    }
  }
  return ChangePreview(before, after, warnings);
}
