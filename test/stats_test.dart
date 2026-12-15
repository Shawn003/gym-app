import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/stats/domain/dashboard_metrics.dart';
import 'package:gym_tracker/features/stats/domain/logged_set.dart';
import 'package:gym_tracker/features/stats/domain/personal_records.dart';

LoggedSet s({
  int sessionId = 1,
  int exerciseId = 1,
  String name = 'Bench',
  double weight = 100,
  int reps = 5,
  bool warmup = false,
  DateTime? date,
}) => LoggedSet(
  sessionId: sessionId,
  exerciseId: exerciseId,
  exerciseName: name,
  weight: weight,
  reps: reps,
  isWarmup: warmup,
  date: date ?? DateTime(2026, 6, 1),
);

void main() {
  group('personal records', () {
    test('computes the four PR types and ignores warm-ups', () {
      final sets = [
        s(weight: 60, reps: 10, warmup: true), // ignored
        s(weight: 100, reps: 5), // e1RM 116.7, vol 500
        s(weight: 110, reps: 3), // heaviest, e1RM 121
        s(weight: 80, reps: 12), // most reps, vol 960
      ];
      final prs = computeAllPrs(sets);
      expect(prs, hasLength(1));
      final p = prs.single;
      expect(p.totalSets, 3);
      expect(p.heaviest.weight, 110);
      expect(p.mostReps.reps, 12);
      expect(p.bestSetVolume.weight * p.bestSetVolume.reps, 960);
      expect(p.bestE1rm.weight, 110); // 110x3 => highest Epley here
    });

    test('separates exercises and sorts by name', () {
      final prs = computeAllPrs([
        s(exerciseId: 2, name: 'Squat', weight: 140, reps: 5),
        s(exerciseId: 1, name: 'Bench', weight: 100, reps: 5),
      ]);
      expect(prs.map((e) => e.exerciseName), ['Bench', 'Squat']);
    });
  });

  group('dashboard metrics', () {
    final now = DateTime(2026, 7, 1); // a Wednesday

    test('weekStart is the Monday of the week', () {
      expect(weekStart(DateTime(2026, 7, 1)), DateTime(2026, 6, 29));
    });

    test('workoutsThisWeek counts only the current week', () {
      final dates = [
        DateTime(2026, 6, 29), // this week
        DateTime(2026, 7, 1), // this week
        DateTime(2026, 6, 20), // earlier
      ];
      expect(workoutsThisWeek(dates, now), 2);
    });

    test('weekStreak counts consecutive weeks, breaks on a gap', () {
      final dates = [
        DateTime(2026, 7, 1), // this week
        DateTime(2026, 6, 24), // last week
        DateTime(2026, 6, 17), // 2 weeks ago
        // gap (no week of 6/8)
        DateTime(2026, 6, 1), // 4 weeks ago
      ];
      expect(weekStreak(dates, now), 3);
      expect(weekStreak(const [], now), 0);
    });

    test('volume + 1RM trends are chronological per session', () {
      final sets = [
        s(sessionId: 1, weight: 100, reps: 5, date: DateTime(2026, 6, 1)),
        s(sessionId: 1, weight: 100, reps: 5, date: DateTime(2026, 6, 1)),
        s(sessionId: 2, weight: 110, reps: 5, date: DateTime(2026, 6, 8)),
      ];
      final vol = volumeTrend(sets);
      expect(vol.map((p) => p.value), [1000, 550]);
      expect(mostLoggedExerciseId(sets), 1);
      expect(e1rmTrend(sets, 1).length, 2);
    });
  });
}
