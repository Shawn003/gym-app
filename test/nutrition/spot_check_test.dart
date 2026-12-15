@Tags(['real-data'])
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/features/backup/data/backup_service.dart';
import 'package:gym_tracker/features/nutrition/data/food_library_service.dart';
import 'package:gym_tracker/features/nutrition/domain/food_library.dart';
import 'package:gym_tracker/features/nutrition/domain/food_search.dart';
import 'package:gym_tracker/features/nutrition/domain/serving.dart';

import '../support/real_backup.dart';

/// Spot-check: 10 common Kerala foods, searched exactly as in the app on the
/// user's real data + the imported library, against reference ranges
/// (kcal per typical serving).
void main() {
  test('10 common Kerala foods are within reference ranges', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await BackupService(db).importJson(realBackups.last.readJson());
    await FoodLibraryService(db).importLibrary(
      parseFoodLibrary(File('assets/food_db/foods.json').readAsStringSync()),
    );
    final foods = await db.select(db.foods).get();

    Food top(String query) => searchFoods(query, [
      for (final f in foods)
        if (!f.isHidden)
          SearchableFood(
            f,
            f.name,
            splitAliases(f.aliases),
            rankOf(isCustom: f.isCustom, source: f.source),
          ),
    ]).first;

    // query, serving to judge, reference kcal range for that serving
    const checks = [
      ('rice', '1 cup (160 g)', 160.0, 180.0, 230.0),
      ('puttu', '1 piece', 100.0, 140.0, 220.0),
      ('appam', '1 appam', 60.0, 90.0, 140.0),
      ('idiyappam', '1 piece (35 g)', 35.0, 40.0, 65.0),
      ('dosa', '1 dosa', 80.0, 110.0, 170.0),
      ('idli', '1 idli', 35.0, 35.0, 60.0),
      ('sambar', '1 cup (200 g)', 200.0, 100.0, 220.0),
      ('fish curry', '1 cup (200 g)', 200.0, 200.0, 380.0),
      ('boiled egg', '1 egg (50 g)', 50.0, 70.0, 80.0),
      ('banana', '1 banana', 100.0, 85.0, 110.0),
    ];
    final rows = <String>[];
    for (final (q, label, grams, lo, hi) in checks) {
      final f = top(q);
      // Per-piece foods: one of their own unit; per-gram foods: [grams].
      final qty = quantityForServing(
        grams: grams,
        count: 1,
        servingLabel: f.servingLabel,
      );
      final kcal = (f.calories ?? 0) * qty;
      final protein = f.proteinG * qty;
      final src =
          sourceLabel(f.source) ?? (f.isCustom ? 'your food' : 'built-in');
      rows.add(
        '| $q | ${f.name} | $src | $label | ${kcal.round()} kcal, '
        '${protein.toStringAsFixed(1)} g protein | ${lo.round()}–${hi.round()} '
        '| ${kcal >= lo && kcal <= hi ? '✅' : '❌'} |',
      );
      expect(kcal, inInclusiveRange(lo, hi), reason: '$q → ${f.name}');
    }
    // ignore: avoid_print
    print(rows.join('\n'));
  });
}
