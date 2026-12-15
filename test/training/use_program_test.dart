@Tags(['real-data'])
library;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/backup/data/backup_service.dart';
import 'package:gym_tracker/features/training/data/training_repository.dart';
import 'package:gym_tracker/features/training/domain/program_library.dart';

import '../support/real_backup.dart';

/// Resolves names to built-in exercises (what the app's resolver does for
/// library names, minus creating picture-library entries).
Future<int? Function(String)> _builtInResolver(AppDatabase db) async {
  final byName = {
    for (final e in await db.select(db.exercises).get())
      if (!e.isCustom) e.name: e.id,
  };
  return (name) => byName[name];
}

Future<List<Template>> _rotation(AppDatabase db) async =>
    (await db.select(db.templates).get())
        .where((t) => t.rotationIndex != null)
        .toList()
      ..sort((a, b) => a.rotationIndex!.compareTo(b.rotationIndex!));

void main() {
  group('libraryAsTemplate', () {
    test('repeated days appear once, in order (Fierce 5 is A/B/A)', () {
      expect(fierce5.days.map((d) => d.name), hasLength(3));
      expect(libraryAsTemplate(fierce5).days.map((d) => d.name), [
        fierce5.days[0].name,
        fierce5.days[1].name,
      ]);
    });

    test('every program keeps all its distinct days, none empty', () {
      for (final p in libraryPrograms) {
        final distinct = {for (final d in p.days) d.name}.toList();
        final t = libraryAsTemplate(p);
        expect(t.days.map((d) => d.name).toList(), distinct, reason: p.name);
        expect(t.days.every((d) => d.slots.isNotEmpty), isTrue);
      }
    });
  });

  test('Use PHUL on a fresh install → 4 routines in rotation order', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final resolve = await _builtInResolver(db);
    final plan = libraryAsTemplate(phul);

    await TrainingRepository(
      db,
    ).applyProgram(plan, resolve: (n) async => resolve(n));

    final rotation = await _rotation(db);
    expect(rotation.map((t) => t.name), plan.days.map((d) => d.name));
    for (final (i, t) in rotation.indexed) {
      final items = await (db.select(
        db.templateItems,
      )..where((x) => x.templateId.equals(t.id))).get();
      expect(items, hasLength(plan.days[i].slots.length), reason: t.name);
    }
  });

  test('Use a program with your real data: history untouched, old routines '
      'kept (just out of the rotation)', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await BackupService(db).importJson(realBackups.last.readJson());
    final mine = await db
        .into(db.templates)
        .insert(
          TemplatesCompanion.insert(
            name: 'My Pull',
            splitType: SplitType.ppl,
            rotationIndex: const Value(0),
          ),
        );
    final history = {
      for (final t in [
        'sessions',
        'session_items',
        'sets',
        'body_metrics',
        'food_entries',
      ])
        t: [
          for (final r in await db.customSelect('SELECT * FROM $t').get())
            r.data,
        ],
    };
    final resolve = await _builtInResolver(db);

    await TrainingRepository(db).applyProgram(
      libraryAsTemplate(fierce5),
      resolve: (n) async => resolve(n),
    );

    await expectRowsPreserved(db, history);
    final old = await (db.select(
      db.templates,
    )..where((t) => t.id.equals(mine))).getSingle();
    expect(old.name, 'My Pull');
    expect(old.rotationIndex, isNull);
    expect((await _rotation(db)).map((t) => t.name), [
      fierce5.days[0].name,
      fierce5.days[1].name,
    ]);
  });
}
