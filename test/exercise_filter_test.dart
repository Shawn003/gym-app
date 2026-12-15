import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/exercises/domain/exercise_filter.dart';

/// Builds an in-memory [Exercise] row without touching the DB schema, so the
/// pure filter can be tested in isolation.
Exercise ex(
  String name, {
  List<Muscle> primary = const [Muscle.chest],
  List<Muscle> secondary = const [],
  Equipment equipment = Equipment.barbell,
  bool isCustom = false,
}) => Exercise(
  id: name.hashCode,
  name: name,
  primaryMuscles: primary,
  secondaryMuscles: secondary,
  equipment: equipment,
  movementPattern: MovementPattern.isolation,
  difficulty: Difficulty.beginner,
  isCustom: isCustom,
  linkStatus: LinkStatus.unlinked,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

void main() {
  final data = [
    ex(
      'Barbell Bench Press',
      primary: [Muscle.chest],
      secondary: [Muscle.triceps],
      equipment: Equipment.barbell,
    ),
    ex(
      'Dumbbell Curl',
      primary: [Muscle.biceps],
      equipment: Equipment.dumbbell,
    ),
    ex(
      'Cable Lateral Raise',
      primary: [Muscle.sideDelts],
      equipment: Equipment.cable,
    ),
    ex(
      'My Custom Lift',
      primary: [Muscle.chest],
      equipment: Equipment.machine,
      isCustom: true,
    ),
  ];

  List<String> names(ExerciseFilter f) =>
      applyExerciseFilter(data, f).map((e) => e.name).toList();

  test('empty filter returns everything', () {
    expect(applyExerciseFilter(data, const ExerciseFilter()).length, 4);
    expect(const ExerciseFilter().isActive, isFalse);
  });

  test('query is a case-insensitive substring on the name', () {
    expect(names(const ExerciseFilter(query: 'curl')), ['Dumbbell Curl']);
    expect(names(const ExerciseFilter(query: '  BENCH ')), [
      'Barbell Bench Press',
    ]);
  });

  test('equipment filter matches any selected type', () {
    expect(names(const ExerciseFilter(equipment: {Equipment.dumbbell})), [
      'Dumbbell Curl',
    ]);
    expect(
      names(
        const ExerciseFilter(equipment: {Equipment.dumbbell, Equipment.cable}),
      ).length,
      2,
    );
  });

  test('muscle filter matches primary OR secondary', () {
    // Triceps is only a SECONDARY muscle on the bench press.
    expect(names(const ExerciseFilter(muscles: {Muscle.triceps})), [
      'Barbell Bench Press',
    ]);
    expect(names(const ExerciseFilter(muscles: {Muscle.chest})).length, 2);
  });

  test('customOnly narrows to user exercises', () {
    expect(names(const ExerciseFilter(customOnly: true)), ['My Custom Lift']);
  });

  test('filters combine (AND across dimensions)', () {
    final f = const ExerciseFilter(
      query: 'lift',
      muscles: {Muscle.chest},
      customOnly: true,
    );
    expect(names(f), ['My Custom Lift']);
    expect(f.activeCount, 3);
  });

  test('repository round-trip: add + delete a custom exercise', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final id = await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: 'Test Custom',
            primaryMuscles: [Muscle.chest],
            equipment: Equipment.dumbbell,
            movementPattern: MovementPattern.isolation,
            difficulty: Difficulty.beginner,
            isCustom: const Value(true),
          ),
        );
    final row = await (db.select(
      db.exercises,
    )..where((t) => t.id.equals(id))).getSingle();
    expect(row.isCustom, isTrue);

    // A built-in must not be deletable via the custom-only delete.
    final builtInDeleted =
        await (db.delete(db.exercises)..where(
              (t) =>
                  t.name.equals('Barbell Bench Press') &
                  t.isCustom.equals(true),
            ))
            .go();
    expect(builtInDeleted, 0);
  });
}
