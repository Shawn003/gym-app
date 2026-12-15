@Tags(['real-data'])
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/features/backup/data/backup_service.dart';
import 'package:gym_tracker/features/nutrition/data/food_library_service.dart';
import 'package:gym_tracker/features/nutrition/data/food_repository.dart';
import 'package:gym_tracker/features/nutrition/domain/food_library.dart';
import 'package:gym_tracker/features/nutrition/domain/food_search.dart';
import 'package:gym_tracker/features/nutrition/domain/serving.dart';

import '../support/real_backup.dart';

void main() {
  final library = parseFoodLibrary(
    File('assets/food_db/foods.json').readAsStringSync(),
  );
  LibraryFood lib(String name) => library.firstWhere((f) => f.name == name);

  group('bundled library', () {
    test('oils and ghee are never 0 kcal (IFCT leaves them blank)', () {
      expect(lib('Coconut oil').kcal, 884);
      expect(lib('Ghee').kcal, greaterThan(850));
    });

    test('~1,400 foods, all per 100 g with all four macros', () {
      expect(library.length, inInclusiveRange(1300, 1600));
      for (final f in library) {
        expect(f.kcal, greaterThan(0), reason: f.name);
        expect(
          [f.proteinG, f.carbsG, f.fatG].every((x) => x >= 0),
          isTrue,
          reason: f.name,
        );
        expect(
          f.proteinG + f.carbsG + f.fatG,
          lessThanOrEqualTo(100),
          reason: f.name,
        );
      }
    });

    test('real-data energy agrees with macros (4/4/9) within 20%', () {
      for (final f in library.where((f) => f.source == 'indb2025')) {
        final est = 4 * f.proteinG + 4 * f.carbsG + 9 * f.fatG;
        if (f.kcal > 20) {
          expect(
            (f.kcal - est).abs() / f.kcal,
            lessThanOrEqualTo(0.2),
            reason: f.name,
          );
        }
      }
    });

    test('known-wrong values are gone, corrected ones present', () {
      final names = {for (final f in library) f.name};
      expect(names, isNot(contains('Boiled egg (Ubla anda)')));
      expect(names, isNot(contains('Rice puttu (Ari puttu)')));
      expect(names, isNot(contains('Plain dosa')));
      expect(
        library.where((f) => f.name == 'Tapioca' && f.source == 'ifct2017'),
        isEmpty,
      );
      final egg = lib('Egg, hard-boiled');
      expect((egg.kcal, egg.proteinG), (155, 12.6));
      expect(lib('Tapioca, raw').kcal, 160);
      expect(lib('Kappa (boiled tapioca)').kcal, 125);
    });

    test('no oil-inflated fried foods; everyday ones present as estimates', () {
      for (final f in library.where((f) => f.source != 'ifct2017')) {
        if (f.fatG > 40) {
          expect(
            f.name,
            matches(
              RegExp(
                r'mayonnaise|dressing|tartare|baghar|tadka|oil|ghee|vanaspati|chips|garlic sauce',
                caseSensitive: false,
              ),
            ),
          );
        }
      }
      for (final n in [
        'Poori',
        'Kerala Parotta',
        'Pazham pori (banana fritter)',
        'Medu vada (urad dal vada)',
        'Banana chips (Kerala)',
        'Unniyappam',
        'Idiyappam',
      ]) {
        expect(lib(n).source, 'estimate', reason: n);
      }
    });
  });

  group('import into your real data (Oct 2 backup)', () {
    late AppDatabase db;
    late FoodLibraryService service;
    late Map<String, List<Map<String, Object?>>> before;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      service = FoodLibraryService(db);
      await BackupService(db).importJson(realBackups.last.readJson());
      before = {
        'foods': [
          for (final r in await db.customSelect('SELECT * FROM foods').get())
            r.data,
        ],
      };
    });
    tearDown(() => db.close());

    test('adds the library, never changes an existing food', () async {
      final plan = await service.importLibrary(library);
      expect(plan.toInsert.length, greaterThan(1300));
      await expectRowsPreserved(db, before);
    });

    test('your foods and built-ins win over every library source', () async {
      final plan = await service.importLibrary(library);
      final skippedFor = {for (final s in plan.skipped) s.food.name: s.reason};
      // Built-in "Sambar" beats INDB "Sambar"; your custom "Apple" beats IFCT.
      expect(skippedFor['Sambar'], contains('built-in'));
      expect(skippedFor['Puttu'], contains('built-in'));
      expect(skippedFor['Appam'], contains('built-in'));
      final apples = (await db.select(db.foods).get()).where(
        (f) => canonical(f.name) == 'aple',
      );
      expect(apples.single.isCustom, isTrue);
    });

    test('importing twice adds nothing', () async {
      await service.importLibrary(library);
      final again = await service.importLibrary(library);
      expect(again.toInsert, isEmpty);
    });

    test(
      'editing an imported food saves YOUR version; reset restores it',
      () async {
        await service.importLibrary(library);
        final repo = FoodRepository(db);
        final idli = (await db.select(db.foods).get()).firstWhere(
          (f) => f.name == 'Upma' && f.source != null,
        );
        await repo.updateFood(
          idli.id,
          name: 'Upma',
          servingLabel: '100 g',
          calories: 150,
          proteinG: 4,
          carbsG: 22,
          fatG: 5,
        );
        var row = (await repo.findById(idli.id))!;
        expect(row.source, startsWith('override:'));
        expect(
          rankOf(isCustom: row.isCustom, source: row.source),
          FoodRank.yours,
        );
        // A re-import never touches it.
        await service.importLibrary(library);
        expect((await repo.findById(idli.id))!.calories, 150);

        final original = library.firstWhere(
          (l) => l.name == 'Upma' && l.source == librarySourceOf(row.source),
        );
        await service.resetToLibrary(idli.id, original);
        row = (await repo.findById(idli.id))!;
        expect(row.calories, original.kcal);
        expect(row.source, isNot(startsWith('override:')));
      },
    );
  });

  group('search', () {
    List<String> search(String q) => searchFoods(q, [
      for (final f in library)
        SearchableFood(f.name, f.name, f.aliases, f.rank),
      // A built-in, which must rank above library foods.
      const SearchableFood('Puttu (built-in)', 'Puttu', [], FoodRank.builtIn),
    ]).take(3).toList();

    test('Kerala spelling variants', () {
      expect(search('porotta').first, 'Kerala Parotta');
      expect(search('parotta').first, 'Kerala Parotta');
      expect(search('pittu').first, 'Puttu (built-in)');
      expect(search('noolappam').first, 'Idiyappam');
      expect(search('idly').first, 'Idli');
      expect(search('sambhar').first, startsWith('Sambar'));
      expect(search('kappa').first, 'Kappa (boiled tapioca)');
    });

    test('estimates rank below real data for the same match', () {
      final r = searchFoods('fish curry', [
        const SearchableFood('est', 'Fish curry', [], FoodRank.estimate),
        const SearchableFood('indb', 'Fish curry', [], FoodRank.indb2025),
      ]);
      expect(r, ['indb', 'est']);
    });
  });

  group('servings', () {
    test('pick dish → pick servings', () {
      expect(servingsFor('Appam', '100 g').first, (
        label: '1 appam',
        grams: 60.0,
      ));
      expect(servingsFor('Sambar', '100 g').first.label, '1 cup');
      expect(servingsFor('Kerala Parotta', '100 g').first.grams, 90);
      expect(servingsFor('Egg, hard-boiled', '100 g').first, (
        label: '1 egg',
        grams: 50.0,
      ));
      expect(servingsFor('Chana masala', '100 g').first.label, isNot('1 tsp'));
      // Per-piece foods keep their own unit.
      expect(servingsFor('Idli', '1 piece'), isEmpty);
    });

    test('2 appams of a per-100 g food = 1.2 servings', () {
      expect(
        quantityForServing(grams: 60, count: 2, servingLabel: '100 g'),
        closeTo(1.2, 1e-9),
      );
      expect(
        quantityForServing(grams: 60, count: 2, servingLabel: '1 piece'),
        2,
      );
    });
  });

  group('eating out', () {
    // name, what you type, serving label, kcal range for that serving
    const cases = [
      ('Chicken shawarma (roll)', 'shawarma', '1 roll', 450, 550),
      ('Chicken shawarma (plate)', 'shawarma plate', '1 plate', 700, 850),
      ('Alfaham (grilled chicken)', 'al faham', 'quarter', 320, 380),
      ('Chicken mandi', 'kuzhimandi', '1 plate', 900, 1100),
      ('Kuboos', 'khubz', '1 kuboos', 150, 180),
      ('Broasted chicken', 'broasted', '1 piece', 270, 330),
      ('Garlic sauce (toum)', 'toum', '1 tbsp', 80, 100),
      ('Kothu parotta', 'kothu porotta', '1 plate', 650, 750),
      ('Chicken noodles', 'chowmein', '1 plate', 500, 600),
      ('Chicken momos (steamed)', 'momos', '1 momo', 50, 60),
      ('Chicken burger', 'burger', '1 burger', 450, 550),
      ('Kerala beef fry', 'beef ularthiyathu', '1 cup', 350, 400),
    ];
    for (final (name, query, serving, lo, hi) in cases) {
      test('$name: found as "$query", $serving = $lo–$hi kcal', () {
        final f = lib(name);
        expect(f.source, 'estimate');
        final found = searchFoods(query, [
          for (final x in library)
            SearchableFood(x.name, x.name, x.aliases, x.rank),
        ]);
        expect(found.take(3), contains(name));
        final sv = servingsFor(
          name,
          '100 g',
        ).firstWhere((s) => s.label == serving);
        final kcal = f.kcal * sv.grams / 100;
        expect(kcal, inInclusiveRange(lo, hi));
      });
    }
  });
}
