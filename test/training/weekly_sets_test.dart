import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/training/domain/models.dart';
import 'package:gym_tracker/features/training/domain/weekly_sets.dart';

void main() {
  const bench = ExerciseInfo(
    id: 1,
    name: 'Bench',
    equipment: Equipment.barbell,
    primaryMuscles: [Muscle.chest],
    secondaryMuscles: [Muscle.triceps, Muscle.frontDelts],
  );

  test(
    'primary = 1 set, secondary = ½, warm-ups ignored, per-week average',
    () {
      final now = DateTime(2026, 10, 1);
      final sessions = [
        for (var w = 0; w < 2; w++)
          SessionRecord(
            id: w,
            date: now.subtract(Duration(days: 7 * w + 1)),
            exercises: [
              ExercisePerformance(
                exerciseId: 1,
                sets: [
                  SetRecord(40, 10, isWarmup: true),
                  for (var i = 0; i < 12; i++) SetRecord(80, 8),
                ],
              ),
            ],
          ),
      ];
      final v = {
        for (final m in weeklyHardSets(
          sessions: sessions,
          exercises: {1: bench},
          now: now,
        ))
          m.muscle: m,
      };
      expect(v[TrainingMuscle.chest]!.setsPerWeek, 12);
      expect(v[TrainingMuscle.chest]!.status, VolumeStatus.ok);
      expect(v[TrainingMuscle.triceps]!.setsPerWeek, 6);
      expect(v[TrainingMuscle.triceps]!.status, VolumeStatus.low);
      expect(v[TrainingMuscle.quads]!.setsPerWeek, 0);
    },
  );

  test('too much volume is flagged as high', () {
    final now = DateTime(2026, 10, 1);
    final s = SessionRecord(
      id: 1,
      date: now,
      exercises: [
        ExercisePerformance(
          exerciseId: 1,
          sets: [for (var i = 0; i < 30; i++) SetRecord(80, 8)],
        ),
      ],
    );
    final chest = weeklyHardSets(
      sessions: [s],
      exercises: {1: bench},
      now: now,
    ).firstWhere((m) => m.muscle == TrainingMuscle.chest);
    expect(chest.status, VolumeStatus.high);
    expect(chest.isFar, isTrue);
    expect(chest.reason, contains('above ~20'));
  });
}
