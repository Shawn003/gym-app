import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/training/domain/exercise_class.dart';
import 'package:gym_tracker/features/training/domain/models.dart';
import 'package:gym_tracker/features/training/domain/progression.dart';

const bench = ExerciseInfo(
  id: 1,
  name: 'Bench Press',
  equipment: Equipment.barbell,
  primaryMuscles: [Muscle.chest],
  movementPattern: MovementPattern.horizontalPush,
  mechanic: Mechanic.compound,
);
const squat = ExerciseInfo(
  id: 2,
  name: 'Squat',
  equipment: Equipment.barbell,
  primaryMuscles: [Muscle.quads, Muscle.glutes],
  movementPattern: MovementPattern.squat,
);
const dbCurl = ExerciseInfo(
  id: 3,
  name: 'Dumbbell Curl',
  equipment: Equipment.dumbbell,
  primaryMuscles: [Muscle.biceps],
  mechanic: Mechanic.isolation,
);
const legExt = ExerciseInfo(
  id: 4,
  name: 'Leg Extension',
  equipment: Equipment.machine,
  primaryMuscles: [Muscle.quads],
  mechanic: Mechanic.isolation,
);

/// Sessions for one exercise, OLDEST first: each is a list of (kg, reps).
List<SessionRecord> history(
  int exerciseId,
  List<List<(double, int)>> sessions, {
  List<bool>? warm,
}) {
  final start = DateTime(2026, 8, 1);
  return [
    for (var i = 0; i < sessions.length; i++)
      SessionRecord(
        id: i + 1,
        date: start.add(Duration(days: 3 * i)),
        exercises: [
          ExercisePerformance(
            exerciseId: exerciseId,
            sets: [for (final (w, r) in sessions[i]) SetRecord(w, r)],
          ),
        ],
      ),
  ];
}

ExerciseTarget target(
  ExerciseInfo e,
  List<SessionRecord> h, {
  int sets = 3,
  int min = 8,
  int max = 10,
  TrainingPhase phase = TrainingPhase.fatLoss,
  double? incrementKg,
}) => targetFor(
  exercise: e,
  plan: RoutineItemPlan(
    exerciseId: e.id,
    targetSets: sets,
    repMin: min,
    repMax: max,
    incrementKg: incrementKg,
  ),
  history: h,
  settings: ProgressionSettings(phase: phase),
);

void main() {
  group('double progression', () {
    test('top of the range on every set → smallest upper-compound jump', () {
      final t = target(
        bench,
        history(1, [
          [(80, 10), (80, 10), (80, 10)],
        ]),
      );
      expect(t.kind, TargetKind.increase);
      expect(t.weight, 82.5);
      expect(t.sets.map((s) => s.reps), [8, 8, 8]);
      expect(t.reason, startsWith('82.5 kg × 8 — you did 80 kg × 10, 10, 10'));
    });

    test('lower-body compound jumps 5 kg, dumbbell 2 kg', () {
      expect(
        target(
          squat,
          history(2, [
            [(100, 10), (100, 10), (100, 10)],
          ]),
        ).weight,
        105,
      );
      expect(
        target(
          dbCurl,
          history(3, [
            [(14, 12), (14, 12), (14, 12)],
          ]),
          min: 10,
          max: 12,
        ).weight,
        16,
      );
    });

    test('a routine override beats the default jump', () {
      expect(
        target(
          bench,
          history(1, [
            [(80, 10), (80, 10), (80, 10)],
          ]),
          incrementKg: 1.25,
        ).weight,
        81.25,
      );
    });

    test('not at the top → same weight, +1 rep on the weakest set', () {
      final t = target(
        bench,
        history(1, [
          [(80, 10), (80, 9), (80, 8)],
        ]),
      );
      expect(t.kind, TargetKind.addRep);
      expect(t.weight, 80);
      expect(t.sets.map((s) => s.reps), [10, 9, 9]);
      expect(t.reason, contains('last time 80 kg × 10, 9, 8'));
    });

    test('fewer sets than planned is not "top of the range"', () {
      final t = target(
        bench,
        history(1, [
          [(80, 10), (80, 10)],
        ]),
      );
      expect(t.kind, TargetKind.addRep);
      expect(t.sets.length, 3);
    });

    test('warm-ups are ignored', () {
      final h = [
        SessionRecord(
          id: 1,
          date: DateTime(2026, 9, 1),
          exercises: [
            ExercisePerformance(
              exerciseId: 1,
              sets: [
                SetRecord(40, 10, isWarmup: true),
                SetRecord(80, 10),
                SetRecord(80, 10),
                SetRecord(80, 10),
              ],
            ),
          ],
        ),
      ];
      expect(target(bench, h).weight, 82.5);
    });

    test('first time: no weight, user picks', () {
      final t = target(bench, const []);
      expect(t.kind, TargetKind.firstTime);
      expect(t.weight, isNull);
      expect(t.reason, startsWith('First time'));
    });
  });

  group('stalls', () {
    test('getting worse over 3 sessions → deload ~10% (any phase)', () {
      final t = target(
        bench,
        history(1, [
          [(80, 10), (80, 10), (80, 9)],
          [(80, 10), (80, 9), (80, 9)],
          [(80, 9), (80, 8), (80, 8)],
          [(80, 8), (80, 7), (80, 6)],
        ]),
      );
      expect(t.kind, TargetKind.deload);
      expect(t.trend, LiftTrend.stalled);
      expect(t.weight, 72.5); // 80 × 0.9 = 72 → nearest 2.5
      expect(t.reason, contains('Deload ~10% from 80 kg'));
    });

    test('flat for 3 sessions in a CUT is "maintained ✓", not a stall', () {
      final t = target(
        bench,
        history(1, [
          [(80, 9), (80, 9), (80, 8)],
          [(80, 9), (80, 9), (80, 8)],
          [(80, 9), (80, 9), (80, 8)],
          [(80, 9), (80, 9), (80, 8)],
        ]),
      );
      expect(t.trend, LiftTrend.maintained);
      expect(t.kind, TargetKind.addRep);
      expect(t.trendNote, contains('✓'));
    });

    test('the same flat line outside a cut IS a stall → deload', () {
      final t = target(
        bench,
        history(1, [
          [(80, 9), (80, 9), (80, 8)],
          [(80, 9), (80, 9), (80, 8)],
          [(80, 9), (80, 9), (80, 8)],
          [(80, 9), (80, 9), (80, 8)],
        ]),
        phase: TrainingPhase.maintain,
      );
      expect(t.kind, TargetKind.deload);
    });

    test('already lowered the weight → rebuild, never deload again', () {
      final t = target(
        bench,
        history(1, [
          [(100, 10), (100, 10), (100, 9)],
          [(100, 9), (100, 9), (100, 8)],
          [(90, 8), (90, 8), (90, 8)],
          [(80, 8), (80, 8), (80, 7)],
        ]),
      );
      expect(t.kind, TargetKind.addRep);
      expect(t.trend, LiftTrend.rebuilding);
      expect(t.weight, 80);
    });

    test('maintained but well below the best says so honestly', () {
      final t = target(
        legExt,
        history(4, [
          [(100, 10), (100, 10), (100, 10)],
          [(80, 12), (80, 12), (80, 12)],
          [(80, 12), (80, 12), (80, 12)],
          [(80, 12), (80, 12), (80, 12)],
          [(80, 12), (80, 12), (80, 12)],
        ]),
        min: 10,
        max: 15,
      );
      expect(t.trend, LiftTrend.maintained);
      expect(t.trendNote, contains('below your best (100 kg × 10'));
    });

    test('a new best in the last 3 sessions = progressing', () {
      final t = target(
        bench,
        history(1, [
          [(80, 8), (80, 8), (80, 8)],
          [(80, 8), (80, 8), (80, 8)],
          [(80, 8), (80, 8), (80, 8)],
          [(80, 9), (80, 8), (80, 8)],
        ]),
      );
      expect(t.trend, LiftTrend.progressing);
    });
  });

  group('swap candidates', () {
    test('same main muscle, your regular exercises first', () {
      const incline = ExerciseInfo(
        id: 10,
        name: 'Incline Press',
        equipment: Equipment.dumbbell,
        primaryMuscles: [Muscle.chest],
        mechanic: Mechanic.compound,
      );
      const fly = ExerciseInfo(
        id: 11,
        name: 'Fly',
        equipment: Equipment.cable,
        primaryMuscles: [Muscle.chest],
        mechanic: Mechanic.isolation,
      );
      final swaps = swapCandidates(
        bench,
        [bench, fly, incline, squat],
        timesUsed: {10: 4},
      );
      expect(swaps.map((e) => e.name), ['Incline Press', 'Fly']);
    });
  });

  group('rep ranges from your habits', () {
    test('default when your usual reps fit', () {
      final r = repRangeFor(bench, [8, 8, 7, 9]);
      expect((r.repMin, r.repMax), (6, 10));
      expect(r.why, isNull);
    });

    test('shifts up when you usually do more reps', () {
      final r = repRangeFor(bench, [15, 15, 14, 15]);
      expect((r.repMin, r.repMax), (12, 20));
      expect(r.why, contains('~15 reps'));
    });
  });
}
