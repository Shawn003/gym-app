import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../domain/plan_volume.dart';
import 'training_repository.dart' show parseAlternatives;

/// Applies program-library changes to your routines, recording what's needed
/// to undo the last one. Only routine definitions change — logged workouts
/// never do.
class LibraryChangeService {
  LibraryChangeService(this._db);

  final AppDatabase _db;

  Future<TemplateItem> _item(int routineId, int index) async {
    final items =
        await (_db.select(_db.templateItems)
              ..where((t) => t.templateId.equals(routineId))
              ..orderBy([(t) => OrderingTerm(expression: t.orderIndex)]))
            .get();
    return items[index];
  }

  Future<void> apply(LibraryChange change, String description) {
    return _db.transaction(() async {
      switch (change) {
        case AddAlternative(
          :final routineId,
          :final itemIndex,
          :final exerciseId,
        ):
          final item = await _item(routineId, itemIndex);
          final alts = parseAlternatives(item.alternatives);
          if (alts.contains(exerciseId) || item.exerciseId == exerciseId) {
            return; // already in this slot
          }
          await _record('add_alternative', description, {
            'itemId': item.id,
            'alternatives': item.alternatives,
          });
          await (_db.update(
            _db.templateItems,
          )..where((t) => t.id.equals(item.id))).write(
            TemplateItemsCompanion(
              alternatives: Value([...alts, exerciseId].join(',')),
              updatedAt: Value(DateTime.now()),
            ),
          );
        case ReplaceExercise(
          :final routineId,
          :final itemIndex,
          :final exerciseId,
        ):
          final item = await _item(routineId, itemIndex);
          await _record('replace', description, {
            'itemId': item.id,
            'exerciseId': item.exerciseId,
            'alternatives': item.alternatives,
          });
          await (_db.update(
            _db.templateItems,
          )..where((t) => t.id.equals(item.id))).write(
            TemplateItemsCompanion(
              exerciseId: Value(exerciseId),
              // The old exercise isn't silently kept in the slot's cycle.
              alternatives: Value(() {
                final alts = parseAlternatives(item.alternatives)
                  ..remove(exerciseId);
                return alts.isEmpty ? null : alts.join(',');
              }()),
              updatedAt: Value(DateTime.now()),
            ),
          );
        case CopyDay(:final name, :final items, :final addToRotation):
          int? rotation;
          if (addToRotation) {
            final max = _db.templates.rotationIndex.max();
            final row = await (_db.selectOnly(
              _db.templates,
            )..addColumns([max])).getSingleOrNull();
            rotation = (row?.read(max) ?? -1) + 1;
          }
          final id = await _db
              .into(_db.templates)
              .insert(
                TemplatesCompanion.insert(
                  name: name,
                  splitType: SplitType.custom,
                  rotationIndex: Value(rotation),
                ),
              );
          for (var i = 0; i < items.length; i++) {
            final it = items[i];
            await _db
                .into(_db.templateItems)
                .insert(
                  TemplateItemsCompanion.insert(
                    templateId: id,
                    exerciseId: it.exerciseId,
                    orderIndex: i,
                    targetSets: Value(it.targetSets),
                    targetReps: Value(it.repMax),
                    repMin: Value(it.repMin),
                    repMax: Value(it.repMax),
                    restSec: Value(it.restSec),
                  ),
                );
          }
          await _record('copy_day', description, {'templateId': id});
      }
    });
  }

  Future<void> _record(
    String kind,
    String description,
    Map<String, Object?> payload,
  ) => _db
      .into(_db.libraryChanges)
      .insert(
        LibraryChangesCompanion.insert(
          kind: kind,
          description: description,
          payload: jsonEncode(payload),
        ),
      );

  /// The most recent change that can still be undone.
  Stream<({int id, String description})?> watchUndoable() {
    return (_db.select(_db.libraryChanges)
          ..where((c) => c.undone.equals(false))
          ..orderBy([
            (c) => OrderingTerm(expression: c.id, mode: OrderingMode.desc),
          ])
          ..limit(1))
        .watchSingleOrNull()
        .map((c) => c == null ? null : (id: c.id, description: c.description));
  }

  /// Undoes the last library change. Returns its description, or null if
  /// there was nothing to undo.
  Future<String?> undoLast() {
    return _db.transaction(() async {
      final last =
          await (_db.select(_db.libraryChanges)
                ..where((c) => c.undone.equals(false))
                ..orderBy([
                  (c) =>
                      OrderingTerm(expression: c.id, mode: OrderingMode.desc),
                ])
                ..limit(1))
              .getSingleOrNull();
      if (last == null) return null;
      final p = jsonDecode(last.payload) as Map<String, dynamic>;
      switch (last.kind) {
        case 'add_alternative':
          await (_db.update(
            _db.templateItems,
          )..where((t) => t.id.equals(p['itemId'] as int))).write(
            TemplateItemsCompanion(
              alternatives: Value(p['alternatives'] as String?),
            ),
          );
        case 'replace':
          await (_db.update(
            _db.templateItems,
          )..where((t) => t.id.equals(p['itemId'] as int))).write(
            TemplateItemsCompanion(
              exerciseId: Value(p['exerciseId'] as int),
              alternatives: Value(p['alternatives'] as String?),
            ),
          );
        case 'copy_day':
          await (_db.delete(
            _db.templates,
          )..where((t) => t.id.equals(p['templateId'] as int))).go();
      }
      await (_db.update(_db.libraryChanges)..where((c) => c.id.equals(last.id)))
          .write(const LibraryChangesCompanion(undone: Value(true)));
      return last.description;
    });
  }
}
