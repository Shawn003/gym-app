import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/nutrition/domain/diary_entry_view.dart';
import 'package:gym_tracker/features/nutrition/domain/nutrition_totals.dart';

Food food(
  String name, {
  double? calories = 100,
  double proteinG = 10,
  double carbsG = 10,
  double fatG = 2,
}) => Food(
  id: name.hashCode,
  name: name,
  servingLabel: '100 g',
  calories: calories,
  proteinG: proteinG,
  carbsG: carbsG,
  fatG: fatG,
  isHidden: false,
  isCustom: false,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

FoodEntry entry(
  int foodId,
  double quantity, {
  MealType meal = MealType.lunch,
}) => FoodEntry(
  id: foodId + quantity.hashCode,
  date: DateTime(2024, 1, 1),
  foodId: foodId,
  quantity: quantity,
  mealType: meal,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

void main() {
  test('nutritionFor scales all macros by quantity', () {
    final f = food('Rice', calories: 130, proteinG: 2.7, carbsG: 28, fatG: 0.3);
    final result = nutritionFor(f, 2);
    expect(result.calories, closeTo(260, 0.01));
    expect(result.proteinG, closeTo(5.4, 0.01));
    expect(result.carbsG, closeTo(56, 0.01));
    expect(result.fatG, closeTo(0.6, 0.01));
  });

  test('nutritionFor with quantity 0 gives zero', () {
    final result = nutritionFor(food('X'), 0);
    expect(result.calories, 0);
  });

  test('sumEntries adds each entry scaled by its own quantity', () {
    final rice = food('Rice', calories: 130, proteinG: 2.7);
    final chicken = food('Chicken', calories: 165, proteinG: 31);
    final entries = [
      DiaryEntryView(entry: entry(rice.id, 2), food: rice),
      DiaryEntryView(entry: entry(chicken.id, 1), food: chicken),
    ];
    final total = sumEntries(entries);
    expect(total.calories, closeTo(130 * 2 + 165, 0.01));
    expect(total.proteinG, closeTo(2.7 * 2 + 31, 0.01));
  });

  test('sumEntries of an empty list is zero', () {
    expect(sumEntries(const []).calories, 0);
  });

  test('nutritionFor treats unknown (null) calories as 0', () {
    final mystery = food('Home Curry', calories: null);
    final result = nutritionFor(mystery, 2);
    expect(result.calories, 0);
    expect(result.proteinG, closeTo(20, 0.01)); // macros can still be known
  });

  test('anyUnknownCalories flags a day containing an unknown-calorie food', () {
    final known = food('Rice');
    final unknown = food('Home Curry', calories: null);
    final entries = [DiaryEntryView(entry: entry(known.id, 1), food: known)];
    expect(anyUnknownCalories(entries), isFalse);
    entries.add(DiaryEntryView(entry: entry(unknown.id, 1), food: unknown));
    expect(anyUnknownCalories(entries), isTrue);
  });
}
