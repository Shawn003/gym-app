import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('onCreate seeds ~80 exercises with mapped enums intact', () async {
    final count = await db.exerciseCount();
    expect(count, greaterThanOrEqualTo(80));

    final bench = await (db.select(
      db.exercises,
    )..where((e) => e.name.equals('Barbell Bench Press'))).getSingle();
    expect(bench.primaryMuscles, contains(Muscle.chest));
    expect(bench.equipment, Equipment.barbell);
    expect(bench.movementPattern, MovementPattern.horizontalPush);
    expect(bench.isCustom, isFalse);
  });

  test('completed-session count only counts finished sessions', () async {
    expect(await db.completedSessionCount(), 0);

    // An in-progress session (endedAt == null) must NOT count.
    await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            startedAt: DateTime.now(),
            unitSnapshot: Unit.kg,
          ),
        );
    expect(await db.completedSessionCount(), 0);

    // A finished session counts.
    await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            startedAt: DateTime.now(),
            endedAt: Value(DateTime.now()),
            unitSnapshot: Unit.kg,
            bodyweightSnapshot: const Value(82.5),
          ),
        );
    expect(await db.completedSessionCount(), 1);
  });

  test('foreign keys cascade on delete', () async {
    final exerciseId = await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: 'Test Lift',
            primaryMuscles: [Muscle.chest],
            equipment: Equipment.barbell,
            movementPattern: MovementPattern.horizontalPush,
            difficulty: Difficulty.beginner,
          ),
        );
    final sessionId = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            startedAt: DateTime.now(),
            unitSnapshot: Unit.kg,
          ),
        );
    final itemId = await db
        .into(db.sessionItems)
        .insert(
          SessionItemsCompanion.insert(
            sessionId: sessionId,
            exerciseId: exerciseId,
            orderIndex: 0,
          ),
        );
    await db
        .into(db.sets)
        .insert(
          SetsCompanion.insert(
            sessionItemId: itemId,
            setNumber: 1,
            weight: const Value(100),
            reps: const Value(5),
          ),
        );

    // Deleting the session should cascade to its items and sets.
    await (db.delete(db.sessions)..where((s) => s.id.equals(sessionId))).go();
    expect((await db.select(db.sessionItems).get()), isEmpty);
    expect((await db.select(db.sets).get()), isEmpty);
  });
}
