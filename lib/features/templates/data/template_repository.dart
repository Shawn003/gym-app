import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../domain/template_view.dart';

/// Data-layer access to templates and their exercise items.
class TemplateRepository {
  TemplateRepository(this._db);

  final AppDatabase _db;

  /// All templates with their exercise counts, alphabetised (reactive).
  Stream<List<TemplateSummary>> watchSummaries() {
    final count = _db.templateItems.id.count();
    final query =
        _db.select(_db.templates).join([
            leftOuterJoin(
              _db.templateItems,
              _db.templateItems.templateId.equalsExp(_db.templates.id),
            ),
          ])
          ..addColumns([count])
          ..groupBy([_db.templates.id])
          ..orderBy([OrderingTerm(expression: _db.templates.name)]);

    return query.watch().map(
      (rows) => rows
          .map(
            (r) => TemplateSummary(
              template: r.readTable(_db.templates),
              itemCount: r.read(count) ?? 0,
            ),
          )
          .toList(),
    );
  }

  Stream<Template?> watchTemplate(int id) => (_db.select(
    _db.templates,
  )..where((t) => t.id.equals(id))).watchSingleOrNull();

  /// The template's items joined with exercise details, ordered by position.
  Stream<List<TemplateItemView>> watchItems(int templateId) {
    final query =
        _db.select(_db.templateItems).join([
            innerJoin(
              _db.exercises,
              _db.exercises.id.equalsExp(_db.templateItems.exerciseId),
            ),
          ])
          ..where(_db.templateItems.templateId.equals(templateId))
          ..orderBy([OrderingTerm(expression: _db.templateItems.orderIndex)]);

    return query.watch().map(
      (rows) => rows
          .map(
            (r) => TemplateItemView(
              item: r.readTable(_db.templateItems),
              exercise: r.readTable(_db.exercises),
            ),
          )
          .toList(),
    );
  }

  Future<int> createTemplate({
    required String name,
    required SplitType splitType,
  }) => _db
      .into(_db.templates)
      .insert(
        TemplatesCompanion.insert(name: name.trim(), splitType: splitType),
      );

  Future<void> updateMeta(int id, {String? name, SplitType? splitType}) =>
      (_db.update(_db.templates)..where((t) => t.id.equals(id))).write(
        TemplatesCompanion(
          name: name == null ? const Value.absent() : Value(name.trim()),
          splitType: splitType == null
              ? const Value.absent()
              : Value(splitType),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Deletes a template; its items cascade away via the FK.
  Future<int> deleteTemplate(int id) =>
      (_db.delete(_db.templates)..where((t) => t.id.equals(id))).go();

  /// Appends an exercise to the template (order = current max + 1).
  Future<int> addItem(
    int templateId,
    int exerciseId, {
    int targetSets = 3,
    int targetReps = 10,
    int? repMin,
    int? repMax,
    int? restSec,
  }) async {
    final maxOrder = _db.templateItems.orderIndex.max();
    final row =
        await (_db.selectOnly(_db.templateItems)
              ..addColumns([maxOrder])
              ..where(_db.templateItems.templateId.equals(templateId)))
            .getSingleOrNull();
    final next = (row?.read(maxOrder) ?? -1) + 1;

    return _db
        .into(_db.templateItems)
        .insert(
          TemplateItemsCompanion.insert(
            templateId: templateId,
            exerciseId: exerciseId,
            orderIndex: next,
            targetSets: Value(targetSets),
            targetReps: Value(repMax ?? targetReps),
            repMin: repMin == null ? const Value.absent() : Value(repMin),
            repMax: repMax == null ? const Value.absent() : Value(repMax),
            restSec: restSec == null ? const Value.absent() : Value(restSec),
          ),
        );
  }

  Future<void> updateTargets(
    int itemId, {
    int? targetSets,
    int? targetReps,
    int? repMin,
    int? repMax,
    int? restSec,
    Value<double?> incrementKg = const Value.absent(),
  }) =>
      (_db.update(_db.templateItems)..where((t) => t.id.equals(itemId))).write(
        TemplateItemsCompanion(
          targetSets: targetSets == null
              ? const Value.absent()
              : Value(targetSets),
          targetReps: targetReps == null
              ? (repMax == null ? const Value.absent() : Value(repMax))
              : Value(targetReps),
          repMin: repMin == null ? const Value.absent() : Value(repMin),
          repMax: repMax == null ? const Value.absent() : Value(repMax),
          restSec: restSec == null ? const Value.absent() : Value(restSec),
          incrementKg: incrementKg,
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Saves superset group numbers ({templateItemId: group or null}).
  Future<void> setSupersetGroups(Map<int, int?> groups) async {
    await _db.batch((batch) {
      for (final MapEntry(key: id, value: g) in groups.entries) {
        batch.update(
          _db.templateItems,
          TemplateItemsCompanion(
            supersetGroup: Value(g),
            updatedAt: Value(DateTime.now()),
          ),
          where: (t) => t.id.equals(id),
        );
      }
    });
  }

  Future<int> removeItem(int itemId) =>
      (_db.delete(_db.templateItems)..where((t) => t.id.equals(itemId))).go();

  /// Persists a new ordering. [orderedItemIds] is the item ids top-to-bottom.
  Future<void> reorderItems(List<int> orderedItemIds) async {
    await _db.batch((batch) {
      for (var i = 0; i < orderedItemIds.length; i++) {
        batch.update(
          _db.templateItems,
          TemplateItemsCompanion(
            orderIndex: Value(i),
            updatedAt: Value(DateTime.now()),
          ),
          where: (t) => t.id.equals(orderedItemIds[i]),
        );
      }
    });
  }
}
