import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../domain/logged_set.dart';

/// Flattens all logged sets (with exercise + session context) for the analytics
/// layers. Only sets from COMPLETED sessions are included.
class StatsRepository {
  StatsRepository(this._db);

  final AppDatabase _db;

  Stream<List<LoggedSet>> watchLoggedSets() {
    final query = _db.select(_db.sets).join([
      innerJoin(
        _db.sessionItems,
        _db.sessionItems.id.equalsExp(_db.sets.sessionItemId),
      ),
      innerJoin(
        _db.exercises,
        _db.exercises.id.equalsExp(_db.sessionItems.exerciseId),
      ),
      innerJoin(
        _db.sessions,
        _db.sessions.id.equalsExp(_db.sessionItems.sessionId),
      ),
    ])..where(_db.sessions.endedAt.isNotNull());

    return query.watch().map(
      (rows) => rows.map((r) {
        final set = r.readTable(_db.sets);
        final exercise = r.readTable(_db.exercises);
        final session = r.readTable(_db.sessions);
        return LoggedSet(
          sessionId: session.id,
          exerciseId: exercise.id,
          exerciseName: exercise.name,
          weight: set.weight,
          reps: set.reps,
          isWarmup: set.isWarmup,
          date: session.startedAt,
          primaryMuscles: exercise.primaryMuscles,
          movementPattern: exercise.movementPattern,
          setNumber: set.setNumber,
        );
      }).toList(),
    );
  }
}
