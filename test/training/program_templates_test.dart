import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/exercises/data/exercise_link_service.dart';
import 'package:gym_tracker/features/exercises/domain/dataset_exercise.dart';
import 'package:gym_tracker/features/exercises/domain/dataset_mapping.dart';
import 'package:gym_tracker/features/training/data/training_repository.dart';
import 'package:gym_tracker/features/training/domain/models.dart';
import 'package:gym_tracker/features/training/domain/program_templates.dart';
import 'package:gym_tracker/features/training/domain/rotation.dart';
import 'package:gym_tracker/features/training/domain/weekly_sets.dart';

/// The user's own custom exercise, used as an alternative when present.
const optionalNames = {'Cable Kickback Triceps'};

void main() {
  late Map<String, ExerciseInfo> builtIns;
  late Map<String, DatasetExercise> dataset;

  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    final rows = await db.select(db.exercises).get(); // seeded built-ins
    builtIns = {for (final e in rows) e.name: exerciseInfoOf(e)};
    await db.close();
    dataset = {
      for (final d
          in (jsonDecode(
                File('assets/exercise_db/exercises.json').readAsStringSync(),
              )
              as List))
        (d as Map)['name'] as String: DatasetExercise.fromJson(
          d.cast<String, dynamic>(),
        ),
    };
  });

  ExerciseInfo info(String name) {
    final b = builtIns[name];
    if (b != null) return b;
    final d = dataset[name]!;
    return ExerciseInfo(
      id: -1,
      name: name,
      equipment: equipmentOf(d),
      primaryMuscles: primaryMusclesOf(d),
      secondaryMuscles: secondaryMusclesOf(d),
    );
  }

  /// Weekly hard sets per muscle at the program's usual frequency (each day
  /// done sessionsPerWeek / days times a week), using each slot's MAIN
  /// exercise. Primary = 1 set, secondary = ½.
  Map<TrainingMuscle, double> weeklySets(ProgramTemplate p) {
    final perRotation = {for (final m in TrainingMuscle.values) m: 0.0};
    for (final d in p.days) {
      for (final s in d.slots) {
        final e = info(s.exercise);
        final primary = {
          for (final m in e.primaryMuscles) ?trainingMuscleOf(m),
        };
        final secondary = {
          for (final m in e.secondaryMuscles) ?trainingMuscleOf(m),
        }..removeAll(primary);
        for (final m in primary) {
          perRotation[m] = perRotation[m]! + s.sets;
        }
        for (final m in secondary) {
          perRotation[m] = perRotation[m]! + s.sets * 0.5;
        }
      }
    }
    final scale = p.sessionsPerWeek / p.days.length;
    return {for (final e in perRotation.entries) e.key: e.value * scale};
  }

  test(
    'every exercise (and alternative) exists — built-in or picture library',
    () {
      for (final p in programTemplates) {
        for (final d in p.days) {
          for (final s in d.slots) {
            for (final n in s.options) {
              if (optionalNames.contains(n)) continue;
              expect(
                builtIns.containsKey(n) || dataset.containsKey(n),
                isTrue,
                reason: '${p.name} ${d.name}: $n',
              );
            }
            expect(s.repMin, lessThan(s.repMax));
            expect(s.sets, inInclusiveRange(3, 4));
          }
        }
      }
    },
  );

  test('your limits: Push 9 (3 chest, 3 shoulders, 3 triceps), Pull ≤8, '
      'Legs ≤5', () {
    final days = {for (final d in pushPullLegs.days) d.name: d};
    expect(days.keys, ['Push', 'Pull', 'Legs']);
    final push = days['Push']!.slots.map((s) => info(s.exercise)).toList();
    int count(Muscle m) =>
        push.where((e) => e.primaryMuscles.first == m).length;
    expect(push.length, 9);
    expect(count(Muscle.chest), 3);
    expect(
      push.where(
        (e) =>
            trainingMuscleOf(e.primaryMuscles.first) ==
            TrainingMuscle.shoulders,
      ),
      hasLength(3),
    );
    expect(count(Muscle.triceps), 3);
    expect(days['Pull']!.slots.length, lessThanOrEqualTo(8));
    expect(days['Legs']!.slots.length, lessThanOrEqualTo(5));
    // Leg days in the other programs respect the 5-exercise cap too.
    expect(
      upperLower.days
          .where((d) => d.name.startsWith('Lower'))
          .every((d) => d.slots.length <= 5),
      isTrue,
    );
  });

  test('weekly volume stays in a sensible range for each program', () {
    for (final p in programTemplates) {
      final v = weeklySets(p);
      for (final m in TrainingMuscle.values) {
        final reason = '${p.name}: ${m.label} = ${v[m]!.toStringAsFixed(1)}';
        if (p == pushPullLegs) {
          // Your structure (Push 9 / Pull 8 / Legs 5): upper body near the
          // top of the range, legs lower because of the 5-exercise cap.
          final legs = {
            TrainingMuscle.quads,
            TrainingMuscle.hamstrings,
            TrainingMuscle.glutes,
          };
          if (m == TrainingMuscle.calves) {
            expect(v[m], greaterThanOrEqualTo(5), reason: reason);
          } else if (legs.contains(m)) {
            expect(v[m], inInclusiveRange(8, 14), reason: reason);
          } else {
            expect(v[m], inInclusiveRange(12, 24), reason: reason);
          }
        } else {
          expect(v[m], inInclusiveRange(8, 20.5), reason: reason);
        }
      }
    }
  });

  test('applying a program: your exercises, picture-library variations, '
      'alternatives stored, old rotation kept', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = TrainingRepository(db);
    final links = ExerciseLinkService(db);
    final oldId = await db
        .into(db.templates)
        .insert(
          TemplatesCompanion.insert(
            name: 'My Push',
            splitType: SplitType.ppl,
            rotationIndex: const Value(0),
          ),
        );

    Future<int?> resolve(String name) async {
      final row = await (db.select(
        db.exercises,
      )..where((e) => e.name.equals(name))).get();
      if (row.isNotEmpty) return row.first.id;
      final d = dataset[name];
      return d == null ? null : links.ensureExercise(d);
    }

    final ids = await repo.applyProgram(pushPullLegs, resolve: resolve);
    final plans = await repo.watchRoutinePlans().first;
    final rotation = rotationOf(plans);
    expect(rotation.map((r) => r.name), ['Push', 'Pull', 'Legs']);
    expect(rotation.map((r) => r.id), ids);
    expect(plans.firstWhere((p) => p.id == oldId).rotationIndex, isNull);

    final push = rotation.first;
    expect(push.items, hasLength(9));
    expect(push.items.first.alternatives, isEmpty); // bench stays fixed
    // Hammer curl slot includes the rope variation from the picture library.
    final pull = rotation[1];
    final names = {
      for (final e in await db.select(db.exercises).get()) e.id: e.name,
    };
    final hammer = pull.items.firstWhere(
      (i) => names[i.exerciseId] == 'Hammer Curl',
    );
    expect(
      hammer.alternatives.map((a) => names[a]),
      contains('Cable Hammer Curls - Rope Attachment'),
    );
    // The custom kickback isn't on a fresh install → simply skipped.
    final pushdown = push.items.firstWhere(
      (i) => names[i.exerciseId] == 'Triceps Pushdown',
    );
    expect(
      pushdown.alternatives.map((a) => names[a]),
      isNot(contains('Cable Kickback Triceps')),
    );
  });
}
