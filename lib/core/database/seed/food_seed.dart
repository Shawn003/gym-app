import 'package:drift/drift.dart';

import '../database.dart';

/// Seeds the built-in food catalogue. Called from `onCreate` and, as a
/// self-heal, from `beforeOpen` when the table is empty — mirrors
/// [seedExercises] in `exercise_seed.dart`.
Future<void> seedFoods(AppDatabase db) async {
  await db.batch((batch) => batch.insertAll(db.foods, foodSeed));
}

/// One-time top-up for installs that already have foods: inserts any
/// catalogue rows from [foodSeed] that aren't present yet (matched by name),
/// mirroring [topUpBuiltinExercises].
Future<void> topUpFoods(AppDatabase db) async {
  final existingNames = (await db.select(db.foods).get())
      .map((f) => f.name)
      .toSet();
  final missing = foodSeed.where(
    (row) => !existingNames.contains(row.name.value),
  );
  if (missing.isEmpty) return;
  await db.batch((batch) => batch.insertAll(db.foods, missing.toList()));
}

/// Terse builder to keep the catalogue readable. Nutrition is per ONE unit of
/// [servingLabel] — a logged entry scales it by quantity.
FoodsCompanion _food(
  String name,
  String servingLabel,
  double calories,
  double proteinG,
  double carbsG,
  double fatG,
) => FoodsCompanion.insert(
  name: name,
  servingLabel: servingLabel,
  calories: Value(calories),
  proteinG: Value(proteinG),
  carbsG: Value(carbsG),
  fatG: Value(fatG),
);

/// Typical values for common Kerala/Indian home cooking and everyday staples.
/// These are estimates, not lab measurements — actual calories vary with how
/// much oil/coconut/ghee goes into a dish. Add a custom food (or edit one) if
/// you want to match a specific recipe or packet label more closely.
final List<FoodsCompanion> foodSeed = [
  // ── Breakfast ──────────────────────────────────────────────────────────
  _food("Doctor's Choice Protein Oats (dry)", '100 g', 385, 20, 55, 6),
  _food('Milk (toned)', '100 ml', 58, 3.1, 4.8, 3),
  _food('Puttu', '1 piece', 150, 3, 30, 3),
  _food('Kadala Curry (black chickpea)', '100 g', 130, 7, 18, 4),
  _food('Vellayappam (Appam)', '1 piece', 120, 2, 22, 3),
  _food('Kerala Egg Roast', '1 egg', 150, 7, 5, 11),
  _food('Idli', '1 piece', 40, 2, 8, 0.2),
  _food('Plain Dosa', '1 piece', 130, 3, 20, 4),

  // ── Lunch ──────────────────────────────────────────────────────────────
  _food('White Rice, cooked', '100 g', 130, 2.7, 28, 0.3),
  _food('Kerala Chicken Curry', '100 g', 180, 14, 5, 12),
  _food('Omelette', '1 egg', 110, 6, 1, 9),
  _food('Kerala Fish Curry', '100 g', 140, 15, 4, 7),
  _food('Thoran (coconut vegetable stir-fry)', '100 g', 90, 2, 8, 6),
  _food('Sambar', '100 g', 70, 3, 10, 2),
  _food('Chapati / Roti', '1 piece', 85, 3, 15, 1.5),
  _food('Curd / Yogurt, plain', '100 g', 60, 3.5, 4.5, 3),

  // ── Evening ────────────────────────────────────────────────────────────
  _food('Tea with milk & sugar', '1 cup', 55, 1.5, 8, 2),
  _food('Samosa', '1 piece', 140, 3, 16, 7),

  // ── Night / gym staples ────────────────────────────────────────────────
  _food('Boiled Egg (whole)', '1 egg', 70, 6, 0.5, 5),
  _food('Fried Egg (whole)', '1 egg', 90, 6, 0.5, 7),
  _food('Boiled Chicken Breast', '100 g', 165, 31, 0, 3.6),
  _food('Banana', '1 medium', 90, 1, 23, 0.3),
];

/// Typical nutrition for foods the user created without knowing the values
/// (added 2026-10-02 at their request). Per ONE unit of the food's serving.
/// Estimates for Kerala home/restaurant versions — editable in the app.
const Map<String, ({double kcal, double protein, double carbs, double fat})>
    customFoodEstimates = {
  'chicken fry': (kcal: 260, protein: 24, carbs: 6, fat: 16), // per 100 g
  'beef roast': (kcal: 250, protein: 22, carbs: 5, fat: 16), // per 100 g
  'moru charru': (kcal: 75, protein: 2.5, carbs: 5, fat: 5), // per 100 g
  'egg puffs': (kcal: 300, protein: 9, carbs: 26, fat: 18), // per piece
  'apple': (kcal: 95, protein: 0.5, carbs: 25, fat: 0.3), // per whole apple
  'kfc chicken': (kcal: 250, protein: 18, carbs: 9, fat: 16), // per piece
  'kappa beef': (kcal: 180, protein: 9, carbs: 18, fat: 8), // per 100 g
};

/// Fills in [customFoodEstimates] for custom foods that still have NO
/// calories. Never overwrites anything the user has entered (only rows with
/// calories IS NULL and all macros still 0). Idempotent.
Future<void> fillMissingCustomFoodNutrition(AppDatabase db) async {
  for (final MapEntry(key: name, value: v) in customFoodEstimates.entries) {
    await db.customStatement(
      'UPDATE foods SET calories = ?, protein_g = ?, carbs_g = ?, fat_g = ?, '
      'updated_at = ? '
      'WHERE is_custom = 1 AND calories IS NULL AND LOWER(TRIM(name)) = ? '
      'AND protein_g = 0 AND carbs_g = 0 AND fat_g = 0',
      [
        v.kcal,
        v.protein,
        v.carbs,
        v.fat,
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        name,
      ],
    );
  }
}
