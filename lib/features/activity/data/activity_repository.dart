import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../domain/activity.dart';

/// Daily steps and cardio sessions.
class ActivityRepository {
  ActivityRepository(this._db);

  final AppDatabase _db;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Sets the step count for [day] (one row per day; saving again replaces).
  Future<void> saveSteps(DateTime day, int steps) async {
    final start = _day(day);
    final end = start.add(const Duration(days: 1));
    final existing =
        await (_db.select(_db.dailySteps)
              ..where(
                (t) =>
                    t.date.isBiggerOrEqualValue(start) &
                    t.date.isSmallerThanValue(end),
              )
              ..limit(1))
            .getSingleOrNull();
    if (existing == null) {
      await _db
          .into(_db.dailySteps)
          .insert(DailyStepsCompanion.insert(date: start, steps: steps));
    } else {
      await (_db.update(
        _db.dailySteps,
      )..where((t) => t.id.equals(existing.id))).write(
        DailyStepsCompanion(
          steps: Value(steps),
          updatedAt: Value(DateTime.now()),
        ),
      );
    }
  }

  Stream<List<DaySteps>> watchSteps({int days = 42}) {
    final since = _day(DateTime.now()).subtract(Duration(days: days));
    return (_db.select(_db.dailySteps)
          ..where((t) => t.date.isBiggerOrEqualValue(since))
          ..orderBy([(t) => OrderingTerm(expression: t.date)]))
        .watch()
        .map((rows) => [for (final r in rows) (day: r.date, steps: r.steps)]);
  }

  Future<int> addCardio({
    required DateTime date,
    required CardioKind kind,
    required int minutes,
    required CardioIntensity intensity,
  }) => _db
      .into(_db.cardioSessions)
      .insert(
        CardioSessionsCompanion.insert(
          date: date,
          kind: kind,
          minutes: minutes,
          intensity: intensity,
        ),
      );

  Future<int> deleteCardio(int id) =>
      (_db.delete(_db.cardioSessions)..where((t) => t.id.equals(id))).go();

  /// Edits an entry in place (same id).
  Future<void> updateCardio(
    int id, {
    required DateTime date,
    required CardioKind kind,
    required int minutes,
    required CardioIntensity intensity,
  }) => (_db.update(_db.cardioSessions)..where((t) => t.id.equals(id))).write(
    CardioSessionsCompanion(
      date: Value(date),
      kind: Value(kind),
      minutes: Value(minutes),
      intensity: Value(intensity),
      updatedAt: Value(DateTime.now()),
    ),
  );

  /// Undo for [deleteCardio]: puts the exact row back (same id and values).
  Future<void> restoreCardio(CardioSession c) =>
      _db.into(_db.cardioSessions).insert(c);

  Stream<List<CardioSession>> watchCardio({int days = 42}) {
    final since = _day(DateTime.now()).subtract(Duration(days: days));
    return (_db.select(_db.cardioSessions)
          ..where((t) => t.date.isBiggerOrEqualValue(since))
          ..orderBy([(t) => OrderingTerm(expression: t.date)]))
        .watch();
  }

  Future<void> saveStepsTarget(int target) async {
    final existing = await (_db.select(
      _db.profiles,
    )..limit(1)).getSingleOrNull();
    final c = ProfilesCompanion(
      stepsTarget: Value(target),
      updatedAt: Value(DateTime.now()),
    );
    if (existing == null) {
      await _db.into(_db.profiles).insert(c);
    } else {
      await (_db.update(
        _db.profiles,
      )..where((t) => t.id.equals(existing.id))).write(c);
    }
  }
}
