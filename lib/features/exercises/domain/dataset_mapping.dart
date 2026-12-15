import '../../../core/database/enums.dart';
import 'dataset_exercise.dart';

/// Translates free-exercise-db's vocabulary into the app's enums, so a dataset
/// entry can be filtered alongside saved exercises and saved as a real
/// exercise row when first used. Pure functions — unit-tested.

Equipment equipmentOf(DatasetExercise d) => switch (d.equipment) {
  'barbell' => Equipment.barbell,
  'dumbbell' => Equipment.dumbbell,
  'cable' => Equipment.cable,
  'machine' => Equipment.machine,
  'body only' => Equipment.bodyweight,
  'kettlebells' => Equipment.kettlebell,
  'bands' => Equipment.band,
  'medicine ball' => Equipment.medicineBall,
  'e-z curl bar' => Equipment.ezBar,
  _ => Equipment.other, // other, exercise ball, foam roll, none
};

List<Muscle> primaryMusclesOf(DatasetExercise d) =>
    _muscles(d.primaryMuscles, d.name);

List<Muscle> secondaryMusclesOf(DatasetExercise d) {
  final primary = primaryMusclesOf(d).toSet();
  return [
    for (final m in _muscles(d.secondaryMuscles, d.name))
      if (!primary.contains(m)) m,
  ];
}

List<Muscle> _muscles(List<String> raw, String name) {
  final out = <Muscle>[];
  for (final r in raw) {
    final m = _muscle(r, name);
    if (m != null && !out.contains(m)) out.add(m);
  }
  return out;
}

Muscle? _muscle(String raw, String name) => switch (raw) {
  'abdominals' => Muscle.abs,
  'abductors' => Muscle.abductors,
  'adductors' => Muscle.adductors,
  'biceps' => Muscle.biceps,
  'calves' => Muscle.calves,
  'chest' => Muscle.chest,
  'forearms' => Muscle.forearms,
  'glutes' => Muscle.glutes,
  'hamstrings' => Muscle.hamstrings,
  'lats' => Muscle.lats,
  'lower back' => Muscle.lowerBack,
  'middle back' => Muscle.upperBack,
  'neck' => Muscle.neck,
  'quadriceps' => Muscle.quads,
  'traps' => Muscle.traps,
  'triceps' => Muscle.triceps,
  // The dataset only says "shoulders"; the name tells us which head.
  'shoulders' => _deltFor(name),
  _ => null,
};

Muscle _deltFor(String name) {
  final n = name.toLowerCase();
  if (n.contains('rear') ||
      (n.contains('reverse') && n.contains('fly')) ||
      n.contains('face pull')) {
    return Muscle.rearDelts;
  }
  if (n.contains('lateral') || n.contains('upright row')) {
    return Muscle.sideDelts;
  }
  return Muscle.frontDelts;
}

Mechanic? mechanicOf(DatasetExercise d) => switch (d.mechanic) {
  'compound' => Mechanic.compound,
  'isolation' => Mechanic.isolation,
  _ => null,
};

Difficulty difficultyOf(DatasetExercise d) => switch (d.level) {
  'intermediate' => Difficulty.intermediate,
  'expert' => Difficulty.advanced,
  _ => Difficulty.beginner,
};

/// Best-effort movement pattern (drives push:pull balance analytics).
MovementPattern movementPatternOf(DatasetExercise d) {
  final name = d.name.toLowerCase();
  final primary = primaryMusclesOf(d).toSet();
  bool has(Muscle m) => primary.contains(m);

  if (has(Muscle.abs) || has(Muscle.obliques)) return MovementPattern.core;
  if (name.contains('carry') || name.contains("farmer")) {
    return MovementPattern.carry;
  }
  if (d.mechanic == 'isolation') return MovementPattern.isolation;
  if (name.contains('lunge') ||
      name.contains('split squat') ||
      name.contains('step up') ||
      name.contains('step-up')) {
    return MovementPattern.lunge;
  }
  if (has(Muscle.quads)) return MovementPattern.squat;
  if (has(Muscle.hamstrings) || has(Muscle.glutes) || has(Muscle.lowerBack)) {
    return MovementPattern.hinge;
  }
  if (has(Muscle.lats) &&
      (name.contains('pulldown') ||
          name.contains('pull-up') ||
          name.contains('pullup') ||
          name.contains('chin'))) {
    return MovementPattern.verticalPull;
  }
  if (has(Muscle.lats) || has(Muscle.upperBack)) {
    return MovementPattern.horizontalPull;
  }
  if (has(Muscle.frontDelts) || has(Muscle.sideDelts)) {
    return d.force == 'pull'
        ? MovementPattern.horizontalPull
        : MovementPattern.verticalPush;
  }
  if (has(Muscle.chest) || has(Muscle.triceps)) {
    return MovementPattern.horizontalPush;
  }
  return MovementPattern.isolation;
}
