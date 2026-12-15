import 'package:drift/drift.dart';

import '../../../core/database/database.dart';

/// Data-layer access to the food catalogue. Presentation talks to this,
/// never to [AppDatabase] directly. Mirrors `ExerciseRepository`.
class FoodRepository {
  FoodRepository(this._db);

  final AppDatabase _db;

  /// All foods, alphabetised, as a reactive stream.
  Stream<List<Food>> watchAll() {
    final query = _db.select(_db.foods)
      ..where((t) => t.isHidden.equals(false))
      ..orderBy([(t) => OrderingTerm(expression: t.name)]);
    return query.watch();
  }

  Future<Food?> findById(int id) =>
      (_db.select(_db.foods)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Inserts a user-created food (isCustom = true). [calories] is nullable —
  /// leave it unset if you don't know it yet; you (or an export read later
  /// by an AI) can fill it in afterwards without losing the logged food.
  Future<int> addCustom({
    required String name,
    required String servingLabel,
    double? calories,
    double proteinG = 0,
    double carbsG = 0,
    double fatG = 0,
  }) {
    return _db
        .into(_db.foods)
        .insert(
          FoodsCompanion.insert(
            name: name.trim(),
            servingLabel: servingLabel.trim(),
            calories: Value(calories),
            proteinG: Value(proteinG),
            carbsG: Value(carbsG),
            fatG: Value(fatG),
            isCustom: const Value(true),
          ),
        );
  }

  Stream<Food?> watchById(int id) => (_db.select(
    _db.foods,
  )..where((t) => t.id.equals(id))).watchSingleOrNull();

  /// Edits a food's name/serving/nutrition (fixing unknown calories, a typo,
  /// or matching a packet label). Logged entries update automatically since
  /// they scale the food's values.
  Future<void> updateFood(
    int id, {
    required String name,
    required String servingLabel,
    required double? calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
  }) async {
    // Editing an imported food saves it as YOUR version: it then ranks above
    // every library source and future imports never touch it.
    final src = (await findById(id))?.source;
    await (_db.update(_db.foods)..where((t) => t.id.equals(id))).write(
      FoodsCompanion(
        source: src == null || src.startsWith('override:')
            ? const Value.absent()
            : Value('override:$src'),
        name: Value(name.trim()),
        servingLabel: Value(servingLabel.trim()),
        calories: Value(calories),
        proteinG: Value(proteinG),
        carbsG: Value(carbsG),
        fatG: Value(fatG),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Foods you've logged whose calories are still unknown — every one of
  /// these makes the day's calorie total an undercount.
  Stream<List<Food>> watchLoggedWithoutCalories() {
    final query =
        _db.select(_db.foods).join([
            innerJoin(
              _db.foodEntries,
              _db.foodEntries.foodId.equalsExp(_db.foods.id),
            ),
          ])
          ..where(_db.foods.calories.isNull())
          ..groupBy([_db.foods.id])
          ..orderBy([OrderingTerm(expression: _db.foods.name)]);
    return query.watch().map(
      (rows) => [for (final r in rows) r.readTable(_db.foods)],
    );
  }

  /// Deletes a CUSTOM food. Built-in (seeded) foods are never deleted.
  Future<int> deleteCustom(int id) {
    return (_db.delete(
      _db.foods,
    )..where((t) => t.id.equals(id) & t.isCustom.equals(true))).go();
  }
}
