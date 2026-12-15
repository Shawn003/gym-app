import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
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

  test('onCreate seeds the built-in food catalogue', () async {
    final count = await db.foodCount();
    expect(count, greaterThanOrEqualTo(20));
  });

  test(
    'addCustom + deleteCustom round-trip, built-ins are protected',
    () async {
      final id = await foods.addCustom(
        name: 'My Protein Shake',
        servingLabel: '1 scoop',
        calories: 120,
        proteinG: 24,
      );
      final saved = await foods.findById(id);
      expect(saved!.name, 'My Protein Shake');
      expect(saved.isCustom, true);

      final deleted = await foods.deleteCustom(id);
      expect(deleted, 1);
      expect(await foods.findById(id), isNull);

      // A built-in can't be deleted through this path.
      final builtIn = (await foods.watchAll().first).firstWhere(
        (f) => !f.isCustom,
      );
      final builtInDeleted = await foods.deleteCustom(builtIn.id);
      expect(builtInDeleted, 0);
    },
  );

  test(
    'logging an entry shows up joined with its food, scoped to its day',
    () async {
      final rice = (await foods.watchAll().first).firstWhere(
        (f) => f.name == 'White Rice, cooked',
      );
      final day = DateTime(2024, 3, 10);

      await diary.addEntry(
        date: day,
        foodId: rice.id,
        quantity: 2,
        mealType: MealType.lunch,
      );

      final onDay = await diary.watchEntriesForDay(day).first;
      expect(onDay, hasLength(1));
      expect(onDay.first.food.name, 'White Rice, cooked');
      expect(onDay.first.entry.quantity, 2);
      expect(onDay.first.entry.mealType, MealType.lunch);

      final nextDay = await diary
          .watchEntriesForDay(day.add(const Duration(days: 1)))
          .first;
      expect(nextDay, isEmpty);
    },
  );

  test('deleteEntry removes it from the day', () async {
    final egg = (await foods.watchAll().first).firstWhere(
      (f) => f.name == 'Boiled Egg (whole)',
    );
    final day = DateTime(2024, 3, 10);
    final entryId = await diary.addEntry(
      date: day,
      foodId: egg.id,
      quantity: 3,
      mealType: MealType.dinner,
    );

    await diary.deleteEntry(entryId);
    expect(await diary.watchEntriesForDay(day).first, isEmpty);
  });
}
