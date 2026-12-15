import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/exercises/domain/exercise_history.dart';
import 'package:gym_tracker/features/stats/domain/logged_set.dart';

LoggedSet s(
  int session,
  DateTime date,
  double w,
  int r, {
  int n = 1,
  bool warm = false,
  int ex = 1,
}) => LoggedSet(
  sessionId: session,
  exerciseId: ex,
  exerciseName: 'Bench',
  weight: w,
  reps: r,
  isWarmup: warm,
  date: date,
  setNumber: n,
);

void main() {
  final d1 = DateTime(2026, 9, 1), d2 = DateTime(2026, 9, 4);
  final sets = [
    s(1, d1, 60, 10, n: 2),
    s(1, d1, 40, 12, n: 1, warm: true),
    s(2, d2, 62.5, 8, n: 1),
    s(2, d2, 100, 3, n: 2, warm: true), // heavy warm-up must not count
    s(3, d2, 200, 5, ex: 2), // another exercise
  ];

  test('recent sessions: newest first, sets in order, one exercise', () {
    final r = recentSessionsFor(sets, 1);
    expect(r.map((e) => e.date), [d2, d1]);
    expect(r.last.sets.map((e) => e.setNumber), [1, 2]);
    expect(r.first.bestSet!.weight, 62.5);
  });

  test('best set ever ignores warm-ups and other exercises', () {
    // 60×10 (e1RM 80) beats 62.5×8 (79.2); the 100×3 warm-up is ignored.
    expect(bestSetEver(sets, 1)!.weight, 60);
  });

  test('limit', () {
    expect(recentSessionsFor(sets, 1, limit: 1).length, 1);
  });
}
