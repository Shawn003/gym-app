import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/body/data/body_repository.dart';
import 'package:gym_tracker/features/nutrition/data/diary_repository.dart';
import 'package:gym_tracker/features/nutrition/data/food_repository.dart';

void main() {
  late AppDatabase db;
  late FoodRepository foods;
  late DiaryRepository diary;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    foods = FoodRepository(db);
    diary = DiaryRepository(db);
  });
  tearDown(() => db.close());

  final today = DateTime(2026, 10, 2);
  final yesterday = DateTime(2026, 10, 1);

  group('custom food calories (the reported bug)', () {
    test('calories typed in are saved and survive', () async {
      final id = await foods.addCustom(
        name: 'Chicken Fry',
        servingLabel: '100 g',
        calories: 260,
        proteinG: 22,
      );
      final f = (await foods.findById(id))!;
      expect(f.calories, 260);
      expect(f.proteinG, 22);
    });

    test('a food logged without calories can be fixed later, and the '
        'reminder clears', () async {
      final id = await foods.addCustom(
        name: 'Kappa Beef',
        servingLabel: '100 g',
      );
      await diary.addEntry(
        date: today,
        foodId: id,
        quantity: 2.5,
        mealType: MealType.lunch,
      );
      expect(
        (await foods.watchLoggedWithoutCalories().first).map((f) => f.name),
        ['Kappa Beef'],
      );

      await foods.updateFood(
        id,
        name: 'Kappa Beef',
        servingLabel: '100 g',
        calories: 210,
        proteinG: 14,
        carbsG: 18,
        fatG: 9,
      );
      expect(await foods.watchLoggedWithoutCalories().first, isEmpty);
      final totals = (await diary.watchDailyTotals(days: 10000).first).single;
      expect(totals.calories, 525); // 2.5 × 210
      expect(totals.complete, isTrue);
    });
  });

  test('quick add logs calories without cluttering food search', () async {
    final before = (await foods.watchAll().first).length;
    await diary.quickAdd(
      date: today,
      mealType: MealType.dinner,
      calories: 650,
      proteinG: 30,
    );
    expect((await foods.watchAll().first).length, before);
    final entries = await diary.watchEntriesForDay(today).first;
    expect(entries.single.food.calories, 650);
    expect(entries.single.food.isHidden, isTrue);
  });

  test("copy yesterday's meal", () async {
    final f = (await foods.watchAll().first).first;
    await diary.addEntry(
      date: yesterday,
      foodId: f.id,
      quantity: 2,
      mealType: MealType.breakfast,
    );
    await diary.addEntry(
      date: yesterday,
      foodId: f.id,
      quantity: 1,
      mealType: MealType.dinner,
    );
    final n = await diary.copyMeal(
      from: yesterday,
      to: today,
      meal: MealType.breakfast,
    );
    expect(n, 1);
    final copied = await diary.watchEntriesForDay(today).first;
    expect(copied.single.entry.quantity, 2);
    expect(copied.single.entry.mealType, MealType.breakfast);
  });

  test('recent/frequent usage counts and skips quick-adds', () async {
    final f = (await foods.watchAll().first).first;
    for (var i = 0; i < 3; i++) {
      await diary.addEntry(
        date: DateTime.now(),
        foodId: f.id,
        quantity: 1.5,
        mealType: MealType.lunch,
      );
    }
    await diary.quickAdd(
      date: DateTime.now(),
      mealType: MealType.snack,
      calories: 200,
    );
    final usage = await diary.watchFoodUsage().first;
    expect(usage.single.food.id, f.id);
    expect(usage.single.count, 3);
    expect(usage.single.lastQuantity, 1.5);
  });

  test('one weigh-in per day: saving again replaces it', () async {
    final body = BodyRepository(db);
    await body.saveWeightForDay(DateTime(2026, 10, 2, 7), 97.8);
    await body.saveWeightForDay(DateTime(2026, 10, 2, 8), 97.4);
    final all = await body.watchMetrics().first;
    expect(all.single.weight, 97.4);
  });
}
