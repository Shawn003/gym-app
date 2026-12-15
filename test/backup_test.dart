@Tags(['real-data'])
library;

import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/backup/data/backup_service.dart';

import 'support/real_backup.dart';

void main() {
  test('export → wipe → import restores all data (round-trip)', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final backup = BackupService(db);

    // Custom exercise + a finished session with a set.
    final exId = await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            name: 'My Lift',
            primaryMuscles: const [Muscle.chest, Muscle.triceps],
            equipment: Equipment.dumbbell,
            movementPattern: MovementPattern.horizontalPush,
            difficulty: Difficulty.beginner,
            isCustom: const Value(true),
          ),
        );
    final sessionId = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            startedAt: DateTime(2026, 7, 2, 9),
            endedAt: Value(DateTime(2026, 7, 2, 10)),
            unitSnapshot: Unit.kg,
            bodyweightSnapshot: const Value(82.5),
          ),
        );
    final itemId = await db
        .into(db.sessionItems)
        .insert(
          SessionItemsCompanion.insert(
            sessionId: sessionId,
            exerciseId: exId,
            orderIndex: 0,
          ),
        );
    await db
        .into(db.sets)
        .insert(
          SetsCompanion.insert(
            sessionItemId: itemId,
            setNumber: 1,
            weight: const Value(60),
            reps: const Value(8),
          ),
        );

    final exportedBefore = await db.exerciseCount();
    final json = await backup.exportJson();

    // Wipe user data.
    await db.customStatement('DELETE FROM sets');
    await db.customStatement('DELETE FROM session_items');
    await db.customStatement('DELETE FROM sessions');
    await db.customStatement('DELETE FROM exercises');
    expect(await db.exerciseCount(), 0);

    // Restore.
    await backup.importJson(json);

    expect(await db.exerciseCount(), exportedBefore);
    final custom = await (db.select(
      db.exercises,
    )..where((e) => e.isCustom.equals(true))).getSingle();
    expect(custom.name, 'My Lift');
    expect(custom.primaryMuscles, [
      Muscle.chest,
      Muscle.triceps,
    ]); // converter round-trip

    final sets = await db.select(db.sets).get();
    expect(sets.single.weight, 60);
    expect(sets.single.reps, 8);

    final session = await db.select(db.sessions).getSingle();
    expect(session.bodyweightSnapshot, 82.5);
    expect(session.unitSnapshot, Unit.kg);
  });

  test('rejects a non-backup file', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    expect(
      () => BackupService(db).importJson('{"hello":"world"}'),
      throwsA(isA<FormatException>()),
    );
  });

  for (final real in realBackups) {
    group('real backup ${real.label}', () {
      late AppDatabase db;
      late BackupService backup;

      setUp(() async {
        db = AppDatabase(NativeDatabase.memory());
        backup = BackupService(db);
        await backup.importJson(real.readJson());
      });
      tearDown(() => db.close());

      test('imports into the current schema with every row intact', () async {
        await expectRowsPreserved(db, real.readTables());
        expect(await db.completedSessionCount(), real.completedInFile);
      });

      test(
        'has a food catalogue (reseeded if the backup predates it)',
        () async {
          expect(await db.foodCount(), greaterThan(0));
        },
      );

      test('export → import → export is lossless', () async {
        final first = jsonDecode(await backup.exportJson()) as Map;
        await backup.importJson(jsonEncode(first));
        final second = jsonDecode(await backup.exportJson()) as Map;
        expect(second['tables'], first['tables']);
        expect(second['schemaVersion'], db.schemaVersion);
      });

      test(
        'readable summary renders (incl. sessions with no exercises)',
        () async {
          final text = await backup.exportReadableSummary();
          expect(text, contains('Workout'));
          expect(text, contains('Total working volume'));
        },
      );

      test(
        'refuses a backup from a newer app version, leaving data alone',
        () async {
          final newer = jsonDecode(await backup.exportJson()) as Map;
          newer['schemaVersion'] = db.schemaVersion + 1;
          await expectLater(
            backup.importJson(jsonEncode(newer)),
            throwsA(isA<FormatException>()),
          );
          await expectRowsPreserved(db, real.readTables());
        },
      );
    });
  }
}
