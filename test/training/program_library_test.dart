@Tags(['real-data'])
library;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/backup/data/backup_service.dart';
import 'package:gym_tracker/features/exercises/domain/dataset_matcher.dart';
import 'package:gym_tracker/features/training/data/library_change_service.dart';
import 'package:gym_tracker/features/training/data/training_repository.dart';
import 'package:gym_tracker/features/training/domain/models.dart';
import 'package:gym_tracker/features/training/domain/plan_volume.dart';
import 'package:gym_tracker/features/training/domain/program_library.dart';
import 'package:gym_tracker/features/training/domain/weekly_sets.dart';

import '../support/dataset.dart';
import '../support/real_backup.dart';

void main() {
  late Map<String, ExerciseInfo> byName;
  late List<Exercise> builtIns;
  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    builtIns = await db.select(db.exercises).get();
    byName = {for (final e in builtIns) e.name: exerciseInfoOf(e)};
    await db.close();
  });

  Iterable<String> allNames() => {
    for (final p in libraryPrograms)
      for (final d in p.days)
        for (final s in d.slots) s.exercise,
  };

  group('library content', () {
    test('your 8 programs, days match days/week', () {
      expect(libraryPrograms.map((p) => p.name), [
        'Reddit PPL',
        'PHUL',
        'PHAT',
        'Generic Bulking Routine',
        'Upper / Lower Hypertrophy',
        'Arnold Split',
        'Classic 5-day Bro Split',
        'Fierce 5',
      ]);
      for (final p in libraryPrograms) {
        expect(p.days.length, p.sessionsPerWeek, reason: p.name);
      }
    });

    test('100% of exercises are built-ins (history + pictures carry over)', () {
      for (final n in allNames()) {
        expect(byName, contains(n), reason: n);
      }
    });

    test('≥90% of them have pictures (auto-linked to the picture library)', () {
      final training = loadBundledDataset().where((d) => d.isTraining).toList();
      final names = allNames().toList();
      final pictured = names.where((n) {
        final e = byName[n]!;
        return matchExercise(
          name: n,
          equipment: e.equipment,
          primaryMuscles: e.primaryMuscles,
          dataset: training,
        ).isAuto;
      }).length;
      // ignore: avoid_print
      print('library exercises with pictures: $pictured / ${names.length}');
      expect(pictured / names.length, greaterThanOrEqualTo(0.9));
    });

    test('level tags and progression notes where the original differs', () {
      expect(fierce5.level, ProgramLevel.beginner);
      expect(phul.level, ProgramLevel.intermediate);
      for (final p in [redditPpl, phul, phat, fierce5]) {
        expect(
          p.progressionNote,
          contains('double progression'),
          reason: p.name,
        );
      }
      // PHAT's power + speed work stored as double-progression rep ranges.
      final power = phat.days.first.slots.first;
      expect((power.repMin, power.repMax), (4, 6));
    });

    test('cut-friendly verdicts follow volume and recovery demand', () {
      final verdicts = {
        for (final p in libraryPrograms)
          p.name: cutFriendliness(
            programWeeklySets(p, byName),
            p.sessionsPerWeek,
          ),
      };
      for (final ok in [
        'PHUL',
        'Generic Bulking Routine',
        'Upper / Lower Hypertrophy',
        'Fierce 5',
      ]) {
        expect(
          verdicts[ok]!.ok,
          isTrue,
          reason: '$ok: ${verdicts[ok]!.reason}',
        );
      }
      for (final no in ['Reddit PPL', 'PHAT', 'Arnold Split']) {
        expect(verdicts[no]!.ok, isFalse, reason: no);
        expect(verdicts[no]!.reason, startsWith('High recovery demand'));
      }
    });
  });

  group('preview', () {
    final ids = <String, int>{};
    late Map<int, ExerciseInfo> byId;
    setUp(() {
      var i = 1;
      for (final n in byName.keys) {
        ids[n] = i++;
      }
      byId = {for (final e in byName.entries) ids[e.key]!: e.value};
    });
    RoutinePlan routine(int id, String name, List<String> ex, {int? rot}) =>
        RoutinePlan(
          id: id,
          name: name,
          rotationIndex: rot,
          items: [
            for (final e in ex)
              RoutineItemPlan(exerciseId: ids[e]!, targetSets: 3),
          ],
        );

    test('replacing an exercise moves volume between muscles; warns when a '
        'muscle goes further outside 10–20', () {
      final routines = [
        routine(1, 'Legs', [
          'Hack Squat',
          'Romanian Deadlift',
          'Leg Extension',
          'Seated Leg Curl',
          'Standing Calf Raise',
        ], rot: 0),
      ];
      final p = previewChange(
        routines: routines,
        change: ReplaceExercise(1, 4, ids['Leg Extension']!),
        byId: byId,
        sessionsPerWeek: 1,
      );
      expect(
        p.after[TrainingMuscle.calves],
        lessThan(p.before[TrainingMuscle.calves]!),
      );
      expect(p.warnings.join(), contains('Calves'));
      expect(p.changed, contains(TrainingMuscle.quads));
    });

    test('main lift = first exercise; needs a confirm', () {
      expect(touchesMainLift(const ReplaceExercise(1, 0, 5)), isTrue);
      expect(touchesMainLift(const AddAlternative(1, 2, 5)), isFalse);
      expect(touchesMainLift(const CopyDay('x', [])), isFalse);
    });

    test('copying a day changes volume only if added to the rotation', () {
      final routines = [
        routine(1, 'Push', ['Barbell Bench Press'], rot: 0),
      ];
      final day = [
        RoutineItemPlan(exerciseId: ids['Hack Squat']!, targetSets: 4),
      ];
      final off = previewChange(
        routines: routines,
        change: CopyDay('Legs', day),
        byId: byId,
        sessionsPerWeek: 2,
      );
      expect(off.changed, isEmpty);
      final on = previewChange(
        routines: routines,
        change: CopyDay('Legs', day, addToRotation: true),
        byId: byId,
        sessionsPerWeek: 2,
      );
      expect(on.changed, contains(TrainingMuscle.quads));
    });
  });

  group('apply + undo on your real data', () {
    late AppDatabase db;
    late LibraryChangeService service;
    late int routineId;
    late Map<String, List<Map<String, Object?>>> history;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      service = LibraryChangeService(db);
      await BackupService(db).importJson(realBackups.last.readJson());
      final ex = {
        for (final e in await db.select(db.exercises).get()) e.name: e.id,
      };
      routineId = await db
          .into(db.templates)
          .insert(
            TemplatesCompanion.insert(
              name: 'Pull',
              splitType: SplitType.ppl,
              rotationIndex: const Value(0),
            ),
          );
      for (final (i, n) in [
        'Lat Pulldown',
        'Seated Cable Row',
        'Hammer Curl',
      ].indexed) {
        await db
            .into(db.templateItems)
            .insert(
              TemplateItemsCompanion.insert(
                templateId: routineId,
                exerciseId: ex[n]!,
                orderIndex: i,
              ),
            );
      }
      history = {
        for (final t in ['sessions', 'session_items', 'sets'])
          t: [
            for (final r in await db.customSelect('SELECT * FROM $t').get())
              r.data,
          ],
      };
    });
    tearDown(() => db.close());

    Future<List<TemplateItem>> items() => (db.select(
      db.templateItems,
    )..where((t) => t.templateId.equals(routineId))).get();

    test('add alternative → undo', () async {
      final face = (await db.select(db.exercises).get()).firstWhere(
        (e) => e.name == 'Face Pull',
      );
      await service.apply(AddAlternative(routineId, 2, face.id), 'alt');
      expect(parseAlternatives((await items())[2].alternatives), [face.id]);
      expect(await service.undoLast(), 'alt');
      expect((await items())[2].alternatives, isNull);
      await expectRowsPreserved(db, history);
    });

    test('replace → undo restores the original exercise', () async {
      final before = (await items())[1].exerciseId;
      final row = (await db.select(db.exercises).get()).firstWhere(
        (e) => e.name == 'T-Bar Row',
      );
      await service.apply(ReplaceExercise(routineId, 1, row.id), 'replace');
      expect((await items())[1].exerciseId, row.id);
      await service.undoLast();
      expect((await items())[1].exerciseId, before);
      await expectRowsPreserved(db, history);
    });

    test('copy day → new routine; undo removes it', () async {
      final ex = (await db.select(db.exercises).get()).firstWhere(
        (e) => e.name == 'Hack Squat',
      );
      await service.apply(
        CopyDay('Legs (PHUL)', [
          RoutineItemPlan(exerciseId: ex.id, targetSets: 4),
        ], addToRotation: true),
        'copy',
      );
      final t = (await db.select(db.templates).get()).firstWhere(
        (t) => t.name == 'Legs (PHUL)',
      );
      expect(t.rotationIndex, 1);
      await service.undoLast();
      expect(
        (await db.select(db.templates).get()).map((t) => t.name),
        isNot(contains('Legs (PHUL)')),
      );
      expect(await service.undoLast(), isNull); // nothing left to undo
      await expectRowsPreserved(db, history);
    });
  });
}
