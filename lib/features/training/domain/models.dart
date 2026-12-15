import '../../../core/database/enums.dart';

/// Plain, Drift-free inputs for the recommendation engine. The data layer
/// builds these from the database; everything in `training/domain` is pure
/// and unit-tested against the user's real history.

/// What the engine needs to know about an exercise.
class ExerciseInfo {
  const ExerciseInfo({
    required this.id,
    required this.name,
    required this.equipment,
    required this.primaryMuscles,
    this.secondaryMuscles = const [],
    this.movementPattern = MovementPattern.isolation,
    this.mechanic,
  });

  final int id;
  final String name;
  final Equipment equipment;
  final List<Muscle> primaryMuscles;
  final List<Muscle> secondaryMuscles;
  final MovementPattern movementPattern;

  /// From the picture library when linked; inferred otherwise.
  final Mechanic? mechanic;
}

/// One logged set.
class SetRecord {
  const SetRecord(this.weight, this.reps, {this.isWarmup = false});
  final double weight;
  final int reps;
  final bool isWarmup;

  bool get isWorking => !isWarmup && weight >= 0 && reps > 0;
}

/// One exercise as performed in one session, sets in order.
class ExercisePerformance {
  const ExercisePerformance({required this.exerciseId, required this.sets});
  final int exerciseId;
  final List<SetRecord> sets;

  List<SetRecord> get workingSets => [
    for (final s in sets)
      if (s.isWorking) s,
  ];
}

/// A finished workout.
class SessionRecord {
  const SessionRecord({
    required this.id,
    required this.date,
    required this.exercises,
    this.templateId,
  });

  final int id;

  /// When it was done (startedAt).
  final DateTime date;
  final int? templateId;
  final List<ExercisePerformance> exercises;

  Set<int> get exerciseIds => {for (final e in exercises) e.exerciseId};

  ExercisePerformance? performanceOf(int exerciseId) {
    for (final e in exercises) {
      if (e.exerciseId == exerciseId) return e;
    }
    return null;
  }
}

/// One exercise slot in a routine.
class RoutineItemPlan {
  const RoutineItemPlan({
    required this.exerciseId,
    this.targetSets = 3,
    this.repMin = 8,
    this.repMax = 12,
    this.restSec = 120,
    this.incrementKg,
    this.alternatives = const [],
    this.supersetGroup,
  });

  final int exerciseId;

  /// Consecutive items with the same non-null number form a superset.
  final int? supersetGroup;

  /// Interchangeable exercises (same muscle/pattern), rotated for variety.
  final List<int> alternatives;

  /// The main exercise first, then the alternatives.
  List<int> get options => [exerciseId, ...alternatives];
  final int targetSets;
  final int repMin;
  final int repMax;
  final int restSec;

  /// Overrides the default jump for this exercise.
  final double? incrementKg;
}

/// A routine (e.g. "Push") and its place in the rotation.
class RoutinePlan {
  const RoutinePlan({
    required this.id,
    required this.name,
    required this.items,
    this.rotationIndex,
  });

  final int id;
  final String name;
  final int? rotationIndex;
  final List<RoutineItemPlan> items;

  /// Every exercise this routine may use, including alternatives.
  Set<int> get exerciseIds => {for (final i in items) ...i.options};
}

/// The user's progression settings (kg).
class ProgressionSettings {
  const ProgressionSettings({
    this.incUpperCompound = 2.5,
    this.incLowerCompound = 5,
    this.incDumbbell = 2,
    this.incIsolation = 2,
    this.phase = TrainingPhase.fatLoss,
  });

  final double incUpperCompound;
  final double incLowerCompound;
  final double incDumbbell;
  final double incIsolation;
  final TrainingPhase phase;
}
