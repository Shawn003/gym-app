import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../domain/food_library.dart';
import '../domain/food_search.dart';

/// Adds the bundled food library to the catalogue. Insert-only: existing
/// rows (your foods, built-ins, earlier imports, your edits) are never
/// changed. Safe to run on every app start — once imported, nothing is left
/// to add.
class FoodLibraryService {
  FoodLibraryService(this._db);

  final AppDatabase _db;

  Future<FoodImportPlan> importLibrary(List<LibraryFood> library) async {
    final rows = await _db.select(_db.foods).get();
    final plan = planFoodImport(
      existing: [
        for (final f in rows)
          if (!f.isHidden)
            (
              name: f.name,
              aliases: splitAliases(f.aliases),
              rank: rankOf(isCustom: f.isCustom, source: f.source),
            ),
      ],
      library: library,
    );
    if (plan.toInsert.isNotEmpty) {
      await _db.batch(
        (b) => b.insertAll(_db.foods, [
          for (final f in plan.toInsert)
            FoodsCompanion.insert(
              name: f.name,
              servingLabel: '100 g',
              calories: Value(f.kcal),
              proteinG: Value(f.proteinG),
              carbsG: Value(f.carbsG),
              fatG: Value(f.fatG),
              source: Value(f.source),
              aliases: Value(f.aliases.isEmpty ? null : f.aliases.join('|')),
            ),
        ]),
      );
    }
    return plan;
  }

  /// Puts an imported food back to its library values (undoing your edits).
  Future<void> resetToLibrary(int foodId, LibraryFood original) =>
      (_db.update(_db.foods)..where((f) => f.id.equals(foodId))).write(
        FoodsCompanion(
          name: Value(original.name),
          servingLabel: const Value('100 g'),
          calories: Value(original.kcal),
          proteinG: Value(original.proteinG),
          carbsG: Value(original.carbsG),
          fatG: Value(original.fatG),
          source: Value(original.source),
          updatedAt: Value(DateTime.now()),
        ),
      );
}

List<String> splitAliases(String? raw) => [
  for (final a in (raw ?? '').split('|'))
    if (a.trim().isNotEmpty) a.trim(),
];

/// The library source behind a food, if it was imported (also for edited
/// imports: "override:indb2025" → "indb2025").
String? librarySourceOf(String? source) => source == null
    ? null
    : source.startsWith('override:')
    ? source.substring('override:'.length)
    : source;
