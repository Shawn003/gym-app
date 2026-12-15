import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';

/// Data-layer access to the exercise catalogue. Presentation talks to this,
/// never to [AppDatabase] directly.
class ExerciseRepository {
  ExerciseRepository(this._db);

  final AppDatabase _db;

  /// All exercises, alphabetised, as a reactive stream.
  Stream<List<Exercise>> watchAll() {
    final query = _db.select(_db.exercises)
      ..orderBy([(t) => OrderingTerm(expression: t.name)]);
    return query.watch();
  }

  /// How many session items + template items reference each exercise
  /// (exercise id → count). Exercises never used are absent.
  Stream<Map<int, int>> watchUsageCounts() {
    return _db
        .customSelect(
          'SELECT exercise_id, COUNT(*) AS n FROM ('
          ' SELECT exercise_id FROM session_items'
          ' UNION ALL SELECT exercise_id FROM template_items'
          ') GROUP BY exercise_id',
          readsFrom: {_db.sessionItems, _db.templateItems},
        )
        .watch()
        .map(
          (rows) => {
            for (final r in rows) r.read<int>('exercise_id'): r.read<int>('n'),
          },
        );
  }

  Future<Exercise?> findById(int id) => (_db.select(
    _db.exercises,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Inserts a user-created exercise (isCustom = true). Returns the new id.
  Future<int> addCustom({
    required String name,
    required List<Muscle> primaryMuscles,
    List<Muscle> secondaryMuscles = const [],
    required Equipment equipment,
    required MovementPattern movementPattern,
    required Difficulty difficulty,
  }) {
    return _db
        .into(_db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: name.trim(),
            primaryMuscles: primaryMuscles,
            secondaryMuscles: Value(secondaryMuscles),
            equipment: equipment,
            movementPattern: movementPattern,
            difficulty: difficulty,
            isCustom: const Value(true),
          ),
        );
  }

  /// Deletes a CUSTOM exercise. Built-in (seeded) exercises are never deleted.
  /// Returns the number of rows removed (0 if it was a built-in or missing).
  Future<int> deleteCustom(int id) {
    return (_db.delete(
      _db.exercises,
    )..where((t) => t.id.equals(id) & t.isCustom.equals(true))).go();
  }
}
