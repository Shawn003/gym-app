@Tags(['real-data'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/seed/food_seed.dart';
import 'package:gym_tracker/features/backup/data/backup_service.dart';
import 'package:gym_tracker/features/nutrition/data/food_repository.dart';

import '../support/real_backup.dart';

void main() {
  test(
    'your 7 foods get calories + macros; nothing you typed is touched',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      // Restoring runs the same catalogue step as app start.
      await BackupService(db).importJson(realBackups.last.readJson());

      final custom = await (db.select(
        db.foods,
      )..where((f) => f.isCustom.equals(true))).get();
      expect(custom.length, 7);
      for (final f in custom) {
        expect(f.calories, isNotNull, reason: f.name);
        expect(f.carbsG + f.proteinG + f.fatG, greaterThan(0), reason: f.name);
      }
      final kappa = custom.firstWhere((f) => f.name == 'Kappa Beef');
      expect((kappa.calories, kappa.carbsG), (180, 18));
      expect(
        await FoodRepository(db).watchLoggedWithoutCalories().first,
        isEmpty,
      );

      // A value you enter yourself is never overwritten.
      await FoodRepository(db).updateFood(
        kappa.id,
        name: 'Kappa Beef',
        servingLabel: '100 g',
        calories: 210,
        proteinG: 10,
        carbsG: 20,
        fatG: 10,
      );
      await fillMissingCustomFoodNutrition(db);
      final again = (await FoodRepository(db).findById(kappa.id))!;
      expect(again.calories, 210);
    },
  );

  test(
    'a new food with the same name but your own macros is left alone',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final id = await FoodRepository(
        db,
      ).addCustom(name: 'Apple', servingLabel: '100 g', proteinG: 0.3);
      await fillMissingCustomFoodNutrition(db);
      expect((await FoodRepository(db).findById(id))!.calories, isNull);
    },
  );
}
