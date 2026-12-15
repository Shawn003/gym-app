import '../../../core/database/database.dart';
import 'diary_entry_view.dart';

/// Summed nutrition — either one scaled food entry, or a running total.
class NutritionTotals {
  const NutritionTotals({
    this.calories = 0,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatG = 0,
  });

  static const zero = NutritionTotals();

  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;

  NutritionTotals operator +(NutritionTotals other) => NutritionTotals(
    calories: calories + other.calories,
    proteinG: proteinG + other.proteinG,
    carbsG: carbsG + other.carbsG,
    fatG: fatG + other.fatG,
  );
}

/// Nutrition contributed by [quantity] units of [food]'s serving. A food
/// with unknown calories (null) contributes 0 to the calorie total — see
/// [anyUnknownCalories] to flag that a total is a lower bound.
NutritionTotals nutritionFor(Food food, double quantity) => NutritionTotals(
  calories: (food.calories ?? 0) * quantity,
  proteinG: food.proteinG * quantity,
  carbsG: food.carbsG * quantity,
  fatG: food.fatG * quantity,
);

/// Sums a day's (or any set of) entries, each paired with its food.
NutritionTotals sumEntries(Iterable<DiaryEntryView> entries) => entries
    .map((e) => nutritionFor(e.food, e.entry.quantity))
    .fold(NutritionTotals.zero, (a, b) => a + b);

/// True if any entry's food has no known calorie value — callers should show
/// the calorie total as a lower bound (e.g. "320+ kcal") rather than exact.
bool anyUnknownCalories(Iterable<DiaryEntryView> entries) =>
    entries.any((e) => e.food.calories == null);
