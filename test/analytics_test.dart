import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/analytics/domain/analytics.dart';
import 'package:gym_tracker/features/stats/domain/logged_set.dart';

LoggedSet s({
  int sessionId = 1,
  double weight = 100,
  int reps = 5,
  bool warmup = false,
  DateTime? date,
  List<Muscle> muscles = const [Muscle.chest],
  MovementPattern pattern = MovementPattern.horizontalPush,
}) => LoggedSet(
  sessionId: sessionId,
  exerciseId: 1,
  exerciseName: 'Ex',
  weight: weight,
  reps: reps,
  isWarmup: warmup,
  date: date ?? DateTime(2026, 6, 3),
  primaryMuscles: muscles,
  movementPattern: pattern,
);

void main() {
  test('weeklyVolume groups by Monday-keyed week', () {
    final sets = [
      s(weight: 100, reps: 5, date: DateTime(2026, 6, 1)), // week of 6/1
      s(weight: 100, reps: 5, date: DateTime(2026, 6, 3)), // same week
      s(weight: 50, reps: 10, date: DateTime(2026, 6, 9)), // next week
      s(
        weight: 999,
        reps: 9,
        warmup: true,
        date: DateTime(2026, 6, 9),
      ), // ignored
    ];
    final v = weeklyVolume(sets);
    expect(v.map((p) => p.value), [1000, 500]);
    expect(v.first.date, DateTime(2026, 6, 1)); // Monday
  });

  test('workoutsPerWeek counts dates per week', () {
    final points = workoutsPerWeek([
      DateTime(2026, 6, 1),
      DateTime(2026, 6, 3),
      DateTime(2026, 6, 9),
    ]);
    expect(points.map((p) => p.value), [2, 1]);
  });

  test('computeBalance splits push/pull and upper/lower by volume', () {
    final sets = [
      s(
        weight: 100,
        reps: 5,
        pattern: MovementPattern.horizontalPush,
        muscles: [Muscle.chest],
      ), // push, upper -> 500
      s(
        weight: 100,
        reps: 5,
        pattern: MovementPattern.verticalPull,
        muscles: [Muscle.lats],
      ), // pull, upper -> 500
      s(
        weight: 100,
        reps: 10,
        pattern: MovementPattern.squat,
        muscles: [Muscle.quads],
      ), // lower -> 1000
    ];
    final b = computeBalance(sets);
    expect(b.pushVolume, 500);
    expect(b.pullVolume, 500);
    expect(b.pushShare, 0.5);
    expect(b.upperVolume, 1000);
    expect(b.lowerVolume, 1000);
    expect(b.lowerShare, 0.5);
  });

  test('musclesByVolume ranks primary muscles', () {
    final sets = [
      s(weight: 100, reps: 5, muscles: [Muscle.chest]), // 500
      s(weight: 100, reps: 5, muscles: [Muscle.chest]), // +500 = 1000
      s(weight: 100, reps: 3, muscles: [Muscle.biceps]), // 300
    ];
    final ranked = musclesByVolume(sets);
    expect(ranked.first.key, Muscle.chest);
    expect(ranked.first.value, 1000);
    expect(ranked[1].key, Muscle.biceps);
  });

  test('ratioLabel formats both directions and edge cases', () {
    expect(ratioLabel(3, 2), '1.5 : 1');
    expect(ratioLabel(2, 4), '1 : 2.0');
    expect(ratioLabel(5, 0), '∞ : 1');
    expect(ratioLabel(0, 0), '—');
  });
}
