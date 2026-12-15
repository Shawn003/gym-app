@Tags(['real-data'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/progress/domain/weekly_review.dart';
import 'package:gym_tracker/features/training/domain/models.dart';
import 'package:gym_tracker/features/training/domain/weekly_sets.dart';

import '../support/real_backup.dart';
import '../support/training_fixture.dart';

void main() {
  final now = DateTime(2026, 10, 2, 9);

  WeeklyReview review(
    List<SessionRecord> sessions,
    Map<int, ExerciseInfo> ex, {
    List<DayIntake> intake = const [],
    double? pct,
    List<MuscleVolume> volume = const [],
  }) => weeklyReview(
    sessions: sessions,
    exercises: ex,
    phase: TrainingPhase.fatLoss,
    intake: intake,
    calorieTarget: 2300,
    proteinTarget: 175,
    weeklyWeightChangePct: pct,
    volume: volume,
    now: now,
  );

  test('your real last week (Oct 2 backup)', () {
    final f = TrainingFixture.from(realBackups.last);
    final r = review(f.sessions, f.exercises);
    expect(r.sessions, 3); // 25, 26, 29 Sep
    final all = [...r.up, ...r.held, ...r.down].map((c) => c.name).toList();
    expect(
      all,
      containsAll(['Lat Pulldown', 'Barbell Bench Press', 'Leg Press']),
    );
    expect(r.adherence.first, startsWith('3 workouts in the last 7 days'));
    // Leg Press was already lowered (160 → 120 kg): rebuild, not "deload".
    expect(r.changes.join(' '), isNot(contains('Leg Press')));
    // No food logged in the fixture window as seen here → nudge to log.
    expect(r.changes.join(' '), contains('Log food on at least 5–6 days'));
  });

  const bench = ExerciseInfo(
    id: 1,
    name: 'Bench',
    equipment: Equipment.barbell,
    primaryMuscles: [Muscle.chest],
    mechanic: Mechanic.compound,
  );
  SessionRecord s(int daysAgo, double w, int reps) => SessionRecord(
    id: daysAgo,
    date: now.subtract(Duration(days: daysAgo)),
    exercises: [
      ExercisePerformance(exerciseId: 1, sets: [SetRecord(w, reps)]),
    ],
  );

  test('a new best goes in "up", with the numbers', () {
    final r = review([s(10, 80, 8), s(2, 80, 10)], {1: bench});
    expect(r.up.single.detail, startsWith('80 kg × 10 — est. 1RM 107 kg'));
    expect(r.headline, contains('1 lift up'));
  });

  test('same as before in a cut = held ✓', () {
    final r = review([s(10, 80, 8), s(2, 80, 8)], {1: bench});
    expect(r.held.single.detail, contains('held in a cut ✓'));
    expect(r.headline, contains('held'));
  });

  test('clearly weaker → needs attention', () {
    final r = review([s(10, 100, 8), s(2, 85, 8)], {1: bench});
    expect(r.down.single.name, 'Bench');
  });

  test('protein misses, fast loss and far-off volume become changes', () {
    final intake = [
      for (var i = 0; i < 6; i++)
        (
          day: DateTime(2026, 9, 26 + i),
          calories: 2200.0,
          proteinG: 100.0,
          complete: true,
        ),
    ];
    final r = review(
      [s(2, 80, 8)],
      {1: bench},
      intake: intake,
      pct: -1.4,
      volume: const [MuscleVolume(TrainingMuscle.calves, 3, 4)],
    );
    final c = r.changes.join(' | ');
    expect(c, contains('Protein: under target'));
    expect(c, contains('faster than 1%'));
    expect(c, contains('Calves: 3.0 hard sets'));
    expect(
      r.adherence.join(' '),
      contains('Protein target (175 g) hit on 0 of 6'),
    );
  });

  test('no workouts this week says so', () {
    final r = review([s(20, 80, 8)], {1: bench});
    expect(r.sessions, 0);
    expect(r.headline, startsWith('No workouts in the last 7 days'));
  });
}
