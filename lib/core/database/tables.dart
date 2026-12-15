import 'package:drift/drift.dart';

import 'converters.dart';
import 'enums.dart';

/// Adds `createdAt` / `updatedAt` to every table. Both default to "now" on
/// insert; `updatedAt` is bumped explicitly by the data layer on every write.
mixin TimestampMixin on Table {
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now())();
}

/// Single-row user profile (id is always 1 in practice). Fields are nullable
/// because the user fills them in gradually.
class Profiles extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  RealColumn get heightCm => real().nullable()();
  TextColumn get sex => textEnum<Sex>().nullable()();
  DateTimeColumn get birthDate => dateTime().nullable()();
  TextColumn get experience => textEnum<Experience>().nullable()();
  TextColumn get goal => textEnum<Goal>().nullable()();
  TextColumn get unitPref => textEnum<Unit>().nullable()();
  TextColumn get activityLevel => textEnum<ActivityLevel>().nullable()();
  TextColumn get themeMode => textEnum<AppThemeMode>().nullable()(); // v3

  // v4 — training settings. Smallest weight jumps (kg) for double
  // progression, by exercise type, and the current phase.
  RealColumn get incUpperCompound =>
      real().withDefault(const Constant(2.5))();
  RealColumn get incLowerCompound =>
      real().withDefault(const Constant(5.0))();
  RealColumn get incDumbbell => real().withDefault(const Constant(2.0))();
  RealColumn get incIsolation => real().withDefault(const Constant(2.0))();
  TextColumn get trainingPhase => textEnum<TrainingPhase>().nullable()();

  // v6 — fat-loss nutrition settings.
  RealColumn get proteinPerKg => real().withDefault(const Constant(1.8))();

  /// Target loss as % of bodyweight per week (0.5–0.75).
  RealColumn get targetLossPct => real().withDefault(const Constant(0.6))();

  /// v7 — daily steps goal.
  IntColumn get stepsTarget => integer().withDefault(const Constant(8000))();
}

/// v10 — changes made from the program library, newest last, so the last
/// one can be undone. [payload] is JSON holding what to restore.
@DataClassName('LibraryChangeRecord')
class LibraryChanges extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => text()();
  TextColumn get description => text()();
  TextColumn get payload => text()();
  BoolColumn get undone => boolean().withDefault(const Constant(false))();
}

/// v7 — one row per day with that day's step count.
class DailySteps extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  IntColumn get steps => integer()();
}

/// v7 — a logged cardio session.
class CardioSessions extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  TextColumn get kind => textEnum<CardioKind>()();
  IntColumn get minutes => integer()();
  TextColumn get intensity => textEnum<CardioIntensity>()();
}

/// Exercise catalogue — both seeded (isCustom = false) and user-created.
class Exercises extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get primaryMuscles => text().map(const MuscleListConverter())();
  TextColumn get secondaryMuscles => text()
      .map(const MuscleListConverter())
      .withDefault(const Constant('[]'))();
  TextColumn get equipment => textEnum<Equipment>()();
  TextColumn get movementPattern => textEnum<MovementPattern>()();
  TextColumn get difficulty => textEnum<Difficulty>()();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();

  // v3 — link to the bundled free-exercise-db dataset (images/instructions are
  // read from the asset by this id, not copied into the DB).
  TextColumn get datasetId => text().nullable()();
  TextColumn get linkStatus =>
      textEnum<LinkStatus>().withDefault(Constant(LinkStatus.unlinked.name))();
  TextColumn get mechanic => textEnum<Mechanic>().nullable()();
}

/// Reusable workout template (e.g. "Push A").
class Templates extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get splitType => textEnum<SplitType>()();

  /// v4 — position in the training rotation (0 = first, e.g. Push → Pull →
  /// Legs). Null = not part of the rotation.
  IntColumn get rotationIndex => integer().nullable()();
}

/// An exercise slot within a [Templates] row, with target sets/reps.
///
/// `orderIndex` is the display order (named to avoid the SQL keyword `order`).
class TemplateItems extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get templateId =>
      integer().references(Templates, #id, onDelete: KeyAction.cascade)();
  IntColumn get exerciseId => integer().references(Exercises, #id)();
  IntColumn get orderIndex => integer()();
  IntColumn get targetSets => integer().withDefault(const Constant(3))();
  IntColumn get targetReps => integer().withDefault(const Constant(10))();

  // v4 — double progression: work within [repMin, repMax]; rest between sets.
  IntColumn get repMin => integer().withDefault(const Constant(8))();
  IntColumn get repMax => integer().withDefault(const Constant(12))();
  IntColumn get restSec => integer().withDefault(const Constant(120))();

  /// Overrides the profile's default weight jump for this exercise (kg).
  RealColumn get incrementKg => real().nullable()();

  /// v8 — interchangeable exercises for this slot (comma-separated exercise
  /// ids). Sessions rotate through them for variety; null = always the same.
  TextColumn get alternatives => text().nullable()();

  /// v11 — consecutive items sharing the same non-null number are done as a
  /// superset (back-to-back, rest after the last one). Null = on its own.
  IntColumn get supersetGroup => integer().nullable()();
}

/// A performed (or in-progress) workout.
///
/// Data rule #1: bodyweight + unit are SNAPSHOTTED here so historical analytics
/// never assume the user's current bodyweight or unit preference.
class Sessions extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
  RealColumn get bodyweightSnapshot => real().nullable()();
  TextColumn get unitSnapshot => textEnum<Unit>()();

  /// v4 — the routine this workout was started from (null = freestyle, or
  /// logged before routines existed). Drives the rotation.
  IntColumn get templateId => integer()
      .nullable()
      .references(Templates, #id, onDelete: KeyAction.setNull)();
}

/// An exercise performed within a [Sessions] row.
class SessionItems extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId =>
      integer().references(Sessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get exerciseId => integer().references(Exercises, #id)();
  IntColumn get orderIndex => integer()();

  /// v11 — consecutive items sharing the same non-null number are done as a
  /// superset (back-to-back, rest after the last one). Null = on its own.
  IntColumn get supersetGroup => integer().nullable()();
}

/// A single logged set. Weight is stored in kg (canonical); convert at the edge.
///
/// Row class is named `WorkoutSet` (not the default `Set`) to avoid colliding
/// with `dart:core`'s `Set`.
@DataClassName('WorkoutSet')
class Sets extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionItemId =>
      integer().references(SessionItems, #id, onDelete: KeyAction.cascade)();
  IntColumn get setNumber => integer()();
  RealColumn get weight => real().withDefault(const Constant(0))();
  IntColumn get reps => integer().withDefault(const Constant(0))();
  RealColumn get rpe => real().nullable()();
  IntColumn get restSec => integer().nullable()();
  BoolColumn get isWarmup => boolean().withDefault(const Constant(false))();
}

/// Body measurements + bodyweight log over time.
class BodyMetrics extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  RealColumn get weight => real().nullable()();
  RealColumn get chest => real().nullable()();
  RealColumn get waist => real().nullable()();
  RealColumn get arms => real().nullable()();
  RealColumn get thighs => real().nullable()();
  RealColumn get calves => real().nullable()();
}

/// Food catalogue — both seeded (isCustom = false) and user-created.
///
/// Nutrition is stored for ONE unit of [servingLabel] (e.g. "100 g", "1
/// piece"); a logged [FoodEntries] row scales it by `quantity`.
class Foods extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get servingLabel => text().withLength(min: 1, max: 40)();
  // Nullable: a food can be logged before its calories are known (e.g. a home
  // dish typed in on the spot) so nothing you ate goes unrecorded.
  RealColumn get calories => real().nullable()();
  RealColumn get proteinG => real().withDefault(const Constant(0))();
  RealColumn get carbsG => real().withDefault(const Constant(0))();
  RealColumn get fatG => real().withDefault(const Constant(0))();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();

  /// v5 — one-off "quick add" entries (just kcal + protein) are stored as
  /// hidden foods so they never clutter search or recent lists.
  BoolColumn get isHidden => boolean().withDefault(const Constant(false))();

  /// v9 — where an imported food came from ('ifct2017', 'indb2025',
  /// 'estimate'); null for built-in and your own foods.
  TextColumn get source => text().nullable()();

  /// v9 — other names to match in search ("Uble chawal", "Porotta"), joined
  /// with '|'.
  TextColumn get aliases => text().nullable()();
}

/// A logged food entry — one food, on one day, at one meal, scaled by
/// [quantity] units of that food's `servingLabel`.
class FoodEntries extends Table with TimestampMixin {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  IntColumn get foodId => integer().references(Foods, #id)();
  RealColumn get quantity => real().withDefault(const Constant(1))();
  TextColumn get mealType => textEnum<MealType>()();
}
