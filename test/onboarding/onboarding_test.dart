@Tags(['real-data'])
library;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/backup/data/backup_service.dart';
import 'package:gym_tracker/features/onboarding/data/onboarding_repository.dart';
import 'package:gym_tracker/features/onboarding/domain/program_recommendation.dart';
import 'package:gym_tracker/features/training/domain/program_library.dart';
import 'package:gym_tracker/features/training/domain/program_templates.dart';

import '../support/real_backup.dart';

Future<Future<int?> Function(String)> _resolver(AppDatabase db) async {
  final byName = {
    for (final e in await db.select(db.exercises).get())
      if (!e.isCustom) e.name: e.id,
  };
  return (name) async => byName[name];
}

/// Every row of every table, for "nothing changed" checks.
Future<Map<String, List<Map<String, Object?>>>> _allRows(AppDatabase db) async {
  return {
    for (final t in db.allTables)
      t.actualTableName: [
        for (final r
            in await db
                .customSelect('SELECT * FROM "${t.actualTableName}"')
                .get())
          r.data,
      ],
  };
}

void main() {
  group('recommendProgram', () {
    test('always 1 + 2 distinct programs with non-empty days', () {
      for (final g in FirstGoal.values) {
        for (var d = 2; d <= 6; d++) {
          for (final e in Experience.values) {
            final r = recommendProgram(goal: g, days: d, experience: e);
            final ids = [
              r.best.plan.id,
              for (final a in r.alternatives) a.plan.id,
            ];
            expect(ids.toSet(), hasLength(3), reason: '$g $d $e');
            for (final p in [r.best, ...r.alternatives]) {
              expect(p.plan.days, isNotEmpty);
              expect(p.plan.days.every((x) => x.slots.isNotEmpty), isTrue);
              expect(p.why, isNotEmpty);
            }
          }
        }
      }
    });

    String best(FirstGoal g, int d, Experience e) =>
        recommendProgram(goal: g, days: d, experience: e).best.plan.name;

    test('follows the agreed table', () {
      const b = Experience.beginner, i = Experience.intermediate;
      // 2–3 days: Fierce 5 for beginners, Full Body otherwise / when cutting.
      expect(best(FirstGoal.buildMuscle, 3, b), fierce5.name);
      expect(best(FirstGoal.loseFat, 3, b), fullBody.name);
      expect(best(FirstGoal.getStronger, 2, i), fullBody.name);
      // 4 days: Upper/Lower (cut / beginner) or PHUL / UL hypertrophy.
      expect(best(FirstGoal.loseFat, 4, i), upperLower.name);
      expect(best(FirstGoal.buildMuscle, 4, b), upperLower.name);
      expect(best(FirstGoal.getStronger, 4, i), phul.name);
      expect(best(FirstGoal.buildMuscle, 4, i), upperLowerHypertrophy.name);
      // 5 days: PHAT or the bro split for experienced lifters.
      expect(best(FirstGoal.getStronger, 5, i), phat.name);
      expect(best(FirstGoal.buildMuscle, 5, i), broSplit.name);
      // 6 days: Reddit PPL (the cut-built PPL when losing fat).
      expect(best(FirstGoal.buildMuscle, 6, b), redditPpl.name);
      expect(best(FirstGoal.loseFat, 6, i), pushPullLegs.name);
    });

    test('advanced counts as intermediate', () {
      for (var d = 2; d <= 6; d++) {
        expect(
          best(FirstGoal.buildMuscle, d, Experience.advanced),
          best(FirstGoal.buildMuscle, d, Experience.intermediate),
        );
      }
    });

    test('goal → profile goal + training phase', () {
      expect(FirstGoal.loseFat.goal, Goal.fatLoss);
      expect(FirstGoal.loseFat.phase, TrainingPhase.fatLoss);
      expect(FirstGoal.buildMuscle.phase, TrainingPhase.gain);
    });
  });

  group('OnboardingRepository', () {
    late AppDatabase db;
    late OnboardingRepository repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = OnboardingRepository(db);
    });
    tearDown(() => db.close());

    test(
      'a fresh install (exercises + foods seeded only) is a new user',
      () async {
        expect(await db.exerciseCount(), greaterThan(0));
        expect(await repo.isNewUser(), isTrue);
        expect(await repo.watchIsNewUser().first, isTrue);
      },
    );

    test('Start with X → its routines in rotation order + profile; welcome '
        'never shows again', () async {
      final r = recommendProgram(
        goal: FirstGoal.getStronger,
        days: 4,
        experience: Experience.intermediate,
      );
      final ok = await repo.complete(
        goal: FirstGoal.getStronger.goal,
        phase: FirstGoal.getStronger.phase,
        experience: Experience.intermediate,
        plan: r.best.plan,
        resolve: await _resolver(db),
      );
      expect(ok, isTrue);

      final rotation =
          (await db.select(db.templates).get())
              .where((t) => t.rotationIndex != null)
              .toList()
            ..sort((a, b) => a.rotationIndex!.compareTo(b.rotationIndex!));
      expect(rotation.map((t) => t.name), r.best.plan.days.map((d) => d.name));
      for (final (i, t) in rotation.indexed) {
        final items = await (db.select(
          db.templateItems,
        )..where((x) => x.templateId.equals(t.id))).get();
        expect(items, hasLength(r.best.plan.days[i].slots.length));
      }

      final profile = await db.select(db.profiles).getSingle();
      expect(profile.goal, Goal.strength);
      expect(profile.experience, Experience.intermediate);
      expect(profile.trainingPhase, TrainingPhase.maintain);
      expect(await repo.isNewUser(), isFalse);
    });

    test('repeated days are skipped (Fierce 5 A/B/A → 2 routines)', () async {
      await repo.complete(
        plan: libraryAsTemplate(fierce5),
        resolve: await _resolver(db),
      );
      expect(await db.select(db.templates).get(), hasLength(2));
    });

    test('Skip → only a profile row; no routines, no sessions', () async {
      expect(await repo.complete(), isTrue);
      expect(await db.select(db.profiles).get(), hasLength(1));
      expect(await db.select(db.templates).get(), isEmpty);
      expect(await db.select(db.sessions).get(), isEmpty);
      expect(await repo.isNewUser(), isFalse);
    });

    test('finishing twice does nothing the second time', () async {
      expect(await repo.complete(), isTrue);
      final before = await _allRows(db);
      expect(
        await repo.complete(plan: fullBody, resolve: await _resolver(db)),
        isFalse,
      );
      expect(await _allRows(db), before);
    });

    test('anyone with a profile, a routine or a workout is not new', () async {
      await db.into(db.profiles).insert(ProfilesCompanion.insert());
      expect(await repo.isNewUser(), isFalse);
    });

    for (final real in realBackups) {
      test('existing user (${real.label}): not new, and every row of every '
          'table is untouched even if complete() is called', () async {
        await BackupService(db).importJson(real.readJson());
        // A routine too, like a real user's.
        await db
            .into(db.templates)
            .insert(
              TemplatesCompanion.insert(
                name: 'Mine',
                splitType: SplitType.custom,
                rotationIndex: const Value(0),
              ),
            );
        expect(await repo.isNewUser(), isFalse);

        final before = await _allRows(db);
        final ok = await repo.complete(
          goal: Goal.strength,
          plan: upperLower,
          resolve: await _resolver(db),
        );
        expect(ok, isFalse);
        expect(await _allRows(db), before);
        await expectRowsPreserved(db, real.readTables());
      });
    }
  });
}
