import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/training/domain/models.dart';
import 'package:gym_tracker/features/training/domain/rotation.dart';

const push = RoutinePlan(
  id: 1,
  name: 'Push',
  rotationIndex: 0,
  items: [RoutineItemPlan(exerciseId: 1), RoutineItemPlan(exerciseId: 2)],
);
const pull = RoutinePlan(
  id: 2,
  name: 'Pull',
  rotationIndex: 1,
  items: [RoutineItemPlan(exerciseId: 3), RoutineItemPlan(exerciseId: 4)],
);
const legs = RoutinePlan(
  id: 3,
  name: 'Legs',
  rotationIndex: 2,
  items: [RoutineItemPlan(exerciseId: 5), RoutineItemPlan(exerciseId: 6)],
);
const routines = [legs, push, pull]; // order in the list doesn't matter

SessionRecord session(
  int id,
  DateTime date,
  List<int> exerciseIds, {
  int? templateId,
}) => SessionRecord(
  id: id,
  date: date,
  templateId: templateId,
  exercises: [
    for (final e in exerciseIds)
      ExercisePerformance(exerciseId: e, sets: const [SetRecord(50, 10)]),
  ],
);

void main() {
  final now = DateTime(2026, 10, 2, 9);

  test('next is the one after your last workout, regardless of gaps', () {
    final n = nextWorkout(
      completed: [
        session(1, DateTime(2026, 9, 1), [3, 4]),
      ], // Pull, a month ago
      routines: routines,
      now: now,
    );
    expect(n.routine!.name, 'Legs');
    expect(n.reason, contains('Pull'));
    expect(n.restDay, isFalse);
  });

  test('wraps around: after Legs comes Push', () {
    final n = nextWorkout(
      completed: [
        session(1, DateTime(2026, 9, 30), [5, 6]),
      ],
      routines: routines,
      now: now,
    );
    expect(n.routine!.name, 'Push');
  });

  test('a session started from a routine counts as that routine', () {
    final n = nextWorkout(
      completed: [
        session(1, DateTime(2026, 9, 30), [9], templateId: 1),
      ],
      routines: routines,
      now: now,
    );
    expect(n.routine!.name, 'Pull');
  });

  test(
    'old sessions match by exercise overlap; unmatched ones are skipped',
    () {
      final n = nextWorkout(
        completed: [
          session(1, DateTime(2026, 9, 28), [1, 2, 99]), // mostly Push
          session(2, DateTime(2026, 9, 30), [97, 98]), // unrelated → skipped
        ],
        routines: routines,
        now: now,
      );
      expect(n.routine!.name, 'Pull');
    },
  );

  test('no history → start of the rotation', () {
    final n = nextWorkout(completed: const [], routines: routines, now: now);
    expect(n.routine!.name, 'Push');
    expect(n.reason, contains('Push → Pull → Legs'));
  });

  test('rest day after training today, or 3 days in a row', () {
    final today = nextWorkout(
      completed: [
        session(1, DateTime(2026, 10, 2, 7), [1, 2]),
      ],
      routines: routines,
      now: now,
    );
    expect(today.restDay, isTrue);
    expect(today.routine!.name, 'Pull'); // still says what's next

    final streak = nextWorkout(
      completed: [
        session(1, DateTime(2026, 9, 29), [1, 2]),
        session(2, DateTime(2026, 9, 30), [3, 4]),
        session(3, DateTime(2026, 10, 1), [5, 6]),
      ],
      routines: routines,
      now: now,
    );
    expect(streak.restDay, isTrue);
    expect(streak.restReason, contains('3 days in a row'));
  });

  test('no routines in rotation → asks you to set them up', () {
    final n = nextWorkout(completed: const [], routines: const [], now: now);
    expect(n.routine, isNull);
  });
}
