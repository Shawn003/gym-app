import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../domain/dataset_exercise.dart';
import '../domain/dataset_mapping.dart';
import '../domain/dataset_matcher.dart';
import '../domain/library_entry.dart';

/// Links exercise rows to bundled dataset entries (for images/instructions)
/// and turns dataset entries into real exercise rows when first used.
///
/// Linking ONLY writes `datasetId` / `linkStatus` / `mechanic` on the exercise
/// row. Sessions, sets and templates keep pointing at the same exercise id, so
/// history is never re-mapped.
class ExerciseLinkService {
  ExerciseLinkService(this._db);

  final AppDatabase _db;

  /// Runs the matcher over every exercise that hasn't been processed yet.
  /// Exact/alias matches on BUILT-IN exercises are linked (status `auto`).
  /// Custom exercises and uncertain matches stay `unlinked` — they surface in
  /// the review screen for the user to decide. Returns how many were linked.
  Future<int> autoLink(List<DatasetExercise> training) async {
    final pending =
        await (_db.select(_db.exercises)..where(
              (e) =>
                  e.linkStatus.equalsValue(LinkStatus.unlinked) &
                  e.datasetId.isNull(),
            ))
            .get();
    var linked = 0;
    await _db.transaction(() async {
      for (final ex in pending) {
        if (ex.isCustom) continue; // the user made it — they confirm it
        final match = matchExercise(
          name: ex.name,
          equipment: ex.equipment,
          primaryMuscles: ex.primaryMuscles,
          dataset: training,
        );
        if (!match.isAuto) continue;
        await _setLink(ex, match.best!, LinkStatus.auto);
        linked++;
      }
    });
    return linked;
  }

  /// The user picked [dataset] for [exercise] (or confirmed the suggestion).
  Future<void> confirm(Exercise exercise, DatasetExercise dataset) =>
      _setLink(exercise, dataset, LinkStatus.confirmed);

  /// Confirms every `auto` link in [exerciseIds] as-is.
  Future<void> confirmAuto(Iterable<int> exerciseIds) {
    return (_db.update(_db.exercises)..where(
          (e) =>
              e.id.isIn(exerciseIds) &
              e.linkStatus.equalsValue(LinkStatus.auto),
        ))
        .write(
          ExercisesCompanion(
            linkStatus: const Value(LinkStatus.confirmed),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  /// The user says nothing in the dataset matches — stop suggesting.
  Future<void> markNoMatch(Exercise exercise) {
    return (_db.update(
      _db.exercises,
    )..where((e) => e.id.equals(exercise.id))).write(
      ExercisesCompanion(
        datasetId: const Value(null),
        linkStatus: const Value(LinkStatus.noMatch),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Returns the exercise row for [dataset], creating it the first time a
  /// dataset entry is added to a workout or routine. Reuses an existing row
  /// already linked to the same entry, so nothing is duplicated.
  Future<int> ensureExercise(DatasetExercise dataset) async {
    final existing =
        await (_db.select(_db.exercises)
              ..where((e) => e.datasetId.equals(dataset.id))
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) return existing.id;

    final primary = primaryMusclesOf(dataset);
    return _db
        .into(_db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: dataset.name,
            primaryMuscles: primary.isEmpty ? const [Muscle.fullBody] : primary,
            secondaryMuscles: Value(secondaryMusclesOf(dataset)),
            equipment: equipmentOf(dataset),
            movementPattern: movementPatternOf(dataset),
            difficulty: difficultyOf(dataset),
            datasetId: Value(dataset.id),
            linkStatus: const Value(LinkStatus.confirmed),
            mechanic: Value(mechanicOf(dataset)),
          ),
        );
  }

  /// The exercise id for a picked library entry — saving a dataset entry as
  /// an exercise the first time it's used.
  Future<int> exerciseIdFor(LibraryEntry entry) async =>
      entry.exercise?.id ?? await ensureExercise(entry.dataset!);

  Future<void> _setLink(
    Exercise exercise,
    DatasetExercise dataset,
    LinkStatus status,
  ) {
    return (_db.update(
      _db.exercises,
    )..where((e) => e.id.equals(exercise.id))).write(
      ExercisesCompanion(
        datasetId: Value(dataset.id),
        linkStatus: Value(status),
        // Fill in compound/isolation only if we don't know it yet.
        mechanic: exercise.mechanic == null
            ? Value(mechanicOf(dataset))
            : const Value.absent(),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }
}
