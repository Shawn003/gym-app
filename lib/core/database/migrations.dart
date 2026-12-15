import 'package:drift/drift.dart';

import 'database.dart';
import 'database.steps.dart';
import 'seed/exercise_seed.dart';
import 'seed/food_seed.dart';

/// Central migration strategy.
///
/// RULES (non-negotiable):
///  * Never drop/recreate a table that holds user data.
///  * Every schema bump adds a numbered step below; existing steps are frozen.
///  * `beforeOpen` enforces foreign keys and self-heals the exercise catalogue.
MigrationStrategy buildMigrationStrategy(AppDatabase db) {
  return MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await seedExercises(db);
      await seedFoods(db);
    },
    // Stepped, additive migrations. Each step runs against a FROZEN copy of
    // that version's schema (generated into database.steps.dart by
    // `dart run drift_dev make-migrations`), so later table changes can never
    // alter how an old step behaves. NEVER edit an existing step, and NEVER
    // drop a user-data table. Built-in catalogues are (re)seeded afterwards by
    // [ensureCatalogues] in beforeOpen, not inside steps.
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        // Nutrition tracking: activity level (for TDEE) + the food catalogue
        // and diary. All additive — no existing table is touched.
        await m.addColumn(schema.profiles, schema.profiles.activityLevel);
        await m.createTable(schema.foods);
        await m.createTable(schema.foodEntries);
      },
      from2To3: (m, schema) async {
        // Exercise library: link to the bundled dataset + compound/isolation,
        // and the theme preference. Existing rows keep their values
        // (linkStatus defaults to 'unlinked' until the matcher runs).
        await m.addColumn(schema.exercises, schema.exercises.datasetId);
        await m.addColumn(schema.exercises, schema.exercises.linkStatus);
        await m.addColumn(schema.exercises, schema.exercises.mechanic);
        await m.addColumn(schema.profiles, schema.profiles.themeMode);
      },
      from3To4: (m, schema) async {
        // Routines with a rotation order + double-progression targets, the
        // routine each workout came from, and training settings.
        await m.addColumn(schema.templates, schema.templates.rotationIndex);
        await m.addColumn(schema.templateItems, schema.templateItems.repMin);
        await m.addColumn(schema.templateItems, schema.templateItems.repMax);
        await m.addColumn(schema.templateItems, schema.templateItems.restSec);
        await m.addColumn(
            schema.templateItems, schema.templateItems.incrementKg);
        await m.addColumn(schema.sessions, schema.sessions.templateId);
        await m.addColumn(
            schema.profiles, schema.profiles.incUpperCompound);
        await m.addColumn(
            schema.profiles, schema.profiles.incLowerCompound);
        await m.addColumn(schema.profiles, schema.profiles.incDumbbell);
        await m.addColumn(schema.profiles, schema.profiles.incIsolation);
        await m.addColumn(schema.profiles, schema.profiles.trainingPhase);
        await cleanUpAbandonedSessions(m.database);
      },
      from4To5: (m, schema) async {
        // Quick-add calories are stored as hidden one-off foods.
        await m.addColumn(schema.foods, schema.foods.isHidden);
      },
      from5To6: (m, schema) async {
        // Fat-loss settings: protein per kg and target weekly loss.
        await m.addColumn(schema.profiles, schema.profiles.proteinPerKg);
        await m.addColumn(schema.profiles, schema.profiles.targetLossPct);
      },
      from6To7: (m, schema) async {
        // Daily steps + cardio log, and a steps goal. New tables only.
        await m.addColumn(schema.profiles, schema.profiles.stepsTarget);
        await m.createTable(schema.dailySteps);
        await m.createTable(schema.cardioSessions);
      },
      from7To8: (m, schema) async {
        // Exercise alternatives per routine slot (variety).
        await m.addColumn(
            schema.templateItems, schema.templateItems.alternatives);
      },
      from8To9: (m, schema) async {
        // Imported food library: source + search aliases per food.
        await m.addColumn(schema.foods, schema.foods.source);
        await m.addColumn(schema.foods, schema.foods.aliases);
      },
      from9To10: (m, schema) async {
        // Undo history for program-library changes.
        await m.createTable(schema.libraryChanges);
      },
      from10To11: (m, schema) async {
        // Supersets: exercises grouped to be done back-to-back, in workouts
        // and in routines. Nullable columns — existing rows stay solo.
        await m.addColumn(
            schema.templateItems, schema.templateItems.supersetGroup);
        await m.addColumn(
            schema.sessionItems, schema.sessionItems.supersetGroup);
      },
    ),
    beforeOpen: (details) async {
      await db.customStatement('PRAGMA foreign_keys = ON');

      await ensureCatalogues(db);
    },
  );
}

/// Self-heal: if a catalogue is empty (fresh install where onCreate was
/// skipped, a wiped table, or a restored backup from before that catalogue
/// existed), reseed it. Otherwise top up any built-ins added since the user's
/// last seed. Never touches user-created rows.
Future<void> ensureCatalogues(AppDatabase db) async {
  if (await db.exerciseCount() == 0) {
    await seedExercises(db);
  } else {
    await topUpBuiltinExercises(db);
  }

  if (await db.foodCount() == 0) {
    await seedFoods(db);
  } else {
    await topUpFoods(db);
  }
  await fillMissingCustomFoodNutrition(db);
}

/// One-time cleanup of workouts that were started but never finished (the
/// user approved this on 2026-10-02). Only touches sessions created more than
/// a day ago, so a workout in progress is never affected:
///  * with exercises → marked finished (ended at its last set, or 1 h after
///    starting if it has no sets), so the exercises count in history;
///  * with no exercises → deleted (they hold nothing).
/// Plain SQL against the v4 schema, so it stays frozen with this step.
Future<void> cleanUpAbandonedSessions(GeneratedDatabase db) async {
  final cutoff =
      DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch ~/
          1000;
  await db.customStatement(
    'UPDATE sessions SET ended_at = MAX(started_at, COALESCE('
    ' (SELECT MAX(st.created_at) FROM sets st'
    '   JOIN session_items si ON st.session_item_id = si.id'
    '   WHERE si.session_id = sessions.id),'
    ' started_at + 3600)) '
    'WHERE ended_at IS NULL AND created_at < ? '
    'AND EXISTS (SELECT 1 FROM session_items si WHERE si.session_id = sessions.id)',
    [cutoff],
  );
  await db.customStatement(
    'DELETE FROM sessions '
    'WHERE ended_at IS NULL AND created_at < ? '
    'AND NOT EXISTS (SELECT 1 FROM session_items si WHERE si.session_id = sessions.id)',
    [cutoff],
  );
}
