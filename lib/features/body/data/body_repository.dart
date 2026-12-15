import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';

/// Data-layer access to the single [Profile] row and the [BodyMetric] log.
class BodyRepository {
  BodyRepository(this._db);

  final AppDatabase _db;

  // ── Profile (single row) ────────────────────────────────────────────────
  Stream<Profile?> watchProfile() =>
      (_db.select(_db.profiles)..limit(1)).watchSingleOrNull();

  Future<Profile?> getProfile() =>
      (_db.select(_db.profiles)..limit(1)).getSingleOrNull();

  /// Creates the profile row if missing, otherwise updates it. All fields are
  /// written (a null clears the field) since the profile form submits in full.
  Future<void> saveProfile({
    double? heightCm,
    Sex? sex,
    DateTime? birthDate,
    Experience? experience,
    Goal? goal,
    Unit? unitPref,
    ActivityLevel? activityLevel,
  }) async {
    final existing = await getProfile();
    final companion = ProfilesCompanion(
      heightCm: Value(heightCm),
      sex: Value(sex),
      birthDate: Value(birthDate),
      experience: Value(experience),
      goal: Value(goal),
      unitPref: Value(unitPref),
      activityLevel: Value(activityLevel),
      updatedAt: Value(DateTime.now()),
    );
    if (existing == null) {
      await _db.into(_db.profiles).insert(companion);
    } else {
      await (_db.update(
        _db.profiles,
      )..where((t) => t.id.equals(existing.id))).write(companion);
    }
  }

  /// Saves just the theme preference (creating the profile row if needed).
  Future<void> setThemeMode(AppThemeMode mode) async {
    final existing = await getProfile();
    final companion = ProfilesCompanion(
      themeMode: Value(mode),
      updatedAt: Value(DateTime.now()),
    );
    if (existing == null) {
      await _db.into(_db.profiles).insert(companion);
    } else {
      await (_db.update(
        _db.profiles,
      )..where((t) => t.id.equals(existing.id))).write(companion);
    }
  }

  // ── Body metrics ────────────────────────────────────────────────────────
  Stream<List<BodyMetric>> watchMetrics() =>
      (_db.select(_db.bodyMetrics)..orderBy([
            (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
          ]))
          .watch();

  Stream<BodyMetric?> watchLatest() =>
      (_db.select(_db.bodyMetrics)
            ..orderBy([
              (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
            ])
            ..limit(1))
          .watchSingleOrNull();

  Future<BodyMetric?> latest() =>
      (_db.select(_db.bodyMetrics)
            ..orderBy([
              (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
            ])
            ..limit(1))
          .getSingleOrNull();

  Future<int> addMetric({
    required DateTime date,
    double? weight,
    double? chest,
    double? waist,
    double? arms,
    double? thighs,
    double? calves,
  }) => _db
      .into(_db.bodyMetrics)
      .insert(
        BodyMetricsCompanion.insert(
          date: date,
          weight: Value(weight),
          chest: Value(chest),
          waist: Value(waist),
          arms: Value(arms),
          thighs: Value(thighs),
          calves: Value(calves),
        ),
      );

  /// Morning check-in: sets today's weight, replacing an earlier weigh-in
  /// from today rather than adding a second one.
  Future<void> saveWeightForDay(DateTime day, double weight) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final existing =
        await (_db.select(_db.bodyMetrics)
              ..where(
                (m) =>
                    m.date.isBiggerOrEqualValue(start) &
                    m.date.isSmallerThanValue(end) &
                    m.weight.isNotNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    if (existing == null) {
      await addMetric(date: day, weight: weight);
    } else {
      await (_db.update(
        _db.bodyMetrics,
      )..where((m) => m.id.equals(existing.id))).write(
        BodyMetricsCompanion(
          weight: Value(weight),
          updatedAt: Value(DateTime.now()),
        ),
      );
    }
  }

  Future<int> deleteMetric(int id) =>
      (_db.delete(_db.bodyMetrics)..where((t) => t.id.equals(id))).go();

  /// Dated bodyweight entries (weight not null), oldest first — for forecasting.
  Stream<List<({DateTime date, double weight})>> watchWeightSeries() {
    return (_db.select(_db.bodyMetrics)
          ..where((m) => m.weight.isNotNull())
          ..orderBy([(m) => OrderingTerm(expression: m.date)]))
        .watch()
        .map(
          (rows) => rows.map((r) => (date: r.date, weight: r.weight!)).toList(),
        );
  }
}
