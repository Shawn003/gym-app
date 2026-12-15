import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/training/domain/models.dart';
import 'package:gym_tracker/features/training/domain/variety.dart';

void main() {
  // Bench (fixed) + 4 accessories with alternatives + 1 fixed.
  const routine = RoutinePlan(
    id: 1,
    name: 'Push',
    items: [
      RoutineItemPlan(exerciseId: 1), // bench — fixed
      RoutineItemPlan(exerciseId: 10, alternatives: [11, 12]),
      RoutineItemPlan(exerciseId: 20, alternatives: [21]),
      RoutineItemPlan(exerciseId: 30, alternatives: [31, 32]),
      RoutineItemPlan(exerciseId: 40, alternatives: [41]),
      RoutineItemPlan(exerciseId: 50), // fixed
    ],
  );

  test('first time: the main exercise in every slot', () {
    expect(exercisesForSession(routine, 0), [1, 10, 20, 30, 40, 50]);
  });

  test('exactly 2 exercises switch each session; fixed lifts never do', () {
    for (var n = 1; n < 20; n++) {
      final before = exercisesForSession(routine, n - 1);
      final after = exercisesForSession(routine, n);
      var changed = 0;
      for (var i = 0; i < before.length; i++) {
        if (before[i] != after[i]) changed++;
      }
      expect(changed, switchesPerSession, reason: 'session $n');
      expect(after.first, 1);
      expect(after.last, 50);
    }
  });

  test('every alternative comes round', () {
    final seen = <int>{};
    for (var n = 0; n < 12; n++) {
      seen.addAll(exercisesForSession(routine, n));
    }
    expect(seen, containsAll([10, 11, 12, 20, 21, 30, 31, 32, 40, 41]));
  });

  test('next session items say what was switched', () {
    SessionRecord done(int id) => SessionRecord(
      id: id,
      date: DateTime(2026, 9, id),
      templateId: 1,
      exercises: const [],
    );
    final next = nextSessionItems(routine, [done(1)]); // 1 done → session #2
    final switched = [
      for (final n in next)
        if (n.switchedFrom != null) (n.switchedFrom, n.item.exerciseId),
    ];
    expect(switched, [(10, 11), (20, 21)]);
    // Sets/reps come from the slot.
    expect(next[1].item.targetSets, routine.items[1].targetSets);
  });
}
