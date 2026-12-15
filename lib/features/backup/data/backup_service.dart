import 'dart:convert';

import '../../../core/database/database.dart';
import '../../../core/database/migrations.dart';
import '../../../core/utils/date_x.dart';
import '../domain/readable_report.dart';

/// Exports/imports the entire local database as JSON — the backup path for a
/// local-only app (covers a lost or new phone).
///
/// Rows are dumped as their RAW column values (primitives), so the format is
/// portable and independent of Dart type converters. Import is a full replace.
class BackupService {
  BackupService(this._db);

  final AppDatabase _db;

  static const String appTag = 'gym_tracker';

  Future<String> exportJson() async {
    final tables = <String, dynamic>{};
    for (final table in _db.allTables) {
      final name = table.actualTableName;
      final rows = await _db.customSelect('SELECT * FROM "$name"').get();
      tables[name] = rows.map((r) => r.data).toList();
    }
    return const JsonEncoder.withIndent('  ').convert({
      'app': appTag,
      'schemaVersion': _db.schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'tables': tables,
    });
  }

  /// Replaces ALL local data with the backup's contents. Throws
  /// [FormatException] if the file isn't a Gym Tracker backup.
  Future<void> importJson(String jsonStr) async {
    final Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    } catch (_) {
      throw const FormatException('That file is not valid JSON.');
    }
    if (decoded['app'] != appTag || decoded['tables'] is! Map) {
      throw const FormatException(
        'That doesn\'t look like a Gym Tracker backup.',
      );
    }
    final backupVersion = decoded['schemaVersion'];
    if (backupVersion is int && backupVersion > _db.schemaVersion) {
      // Its tables may have columns this app doesn't know — refuse rather
      // than import half of it.
      throw const FormatException(
        'This backup was made by a newer version of the app. '
        'Update the app, then import it again.',
      );
    }
    final tablesJson = (decoded['tables'] as Map).cast<String, dynamic>();

    // FK enforcement can't be toggled inside a transaction, so do it around one.
    await _db.customStatement('PRAGMA foreign_keys = OFF');
    try {
      await _db.transaction(() async {
        for (final table in _db.allTables) {
          await _db.customStatement('DELETE FROM "${table.actualTableName}"');
        }
        for (final table in _db.allTables) {
          final name = table.actualTableName;
          final rows = (tablesJson[name] as List?) ?? const [];
          for (final row in rows) {
            final map = (row as Map).cast<String, dynamic>();
            if (map.isEmpty) continue;
            final cols = map.keys.toList();
            final colList = cols.map((c) => '"$c"').join(', ');
            final placeholders = List.filled(cols.length, '?').join(', ');
            final args = [for (final c in cols) map[c] as Object?];
            await _db.customStatement(
              'INSERT INTO "$name" ($colList) VALUES ($placeholders)',
              args,
            );
          }
        }
      });
    } finally {
      await _db.customStatement('PRAGMA foreign_keys = ON');
    }

    // A backup from an older app version may predate a catalogue (e.g. v1
    // had no foods table) — reseed built-ins so the app isn't left empty.
    await ensureCatalogues(_db);

    // Refresh every watching stream so the UI reflects the restored data.
    _db.markTablesUpdated(_db.allTables);
  }

  /// A plain-text log of every workout and food entry, grouped by day —
  /// meant to be readable by a person (or an AI) without parsing JSON. This
  /// is a companion to [exportJson], not a replacement: importing only
  /// understands the JSON format.
  Future<String> exportReadableSummary() async {
    final sessions = await _db.select(_db.sessions).get();
    final items = await _db.select(_db.sessionItems).get();
    final exercisesById = {
      for (final e in await _db.select(_db.exercises).get()) e.id: e,
    };
    final sets = await _db.select(_db.sets).get();
    final foodEntries = await _db.select(_db.foodEntries).get();
    final foodsById = {
      for (final f in await _db.select(_db.foods).get()) f.id: f,
    };

    final setsByItem = <int, List<WorkoutSet>>{};
    for (final s in sets) {
      setsByItem.putIfAbsent(s.sessionItemId, () => []).add(s);
    }
    final itemsBySession = <int, List<SessionItem>>{};
    for (final it in items) {
      itemsBySession.putIfAbsent(it.sessionId, () => []).add(it);
    }

    final sessionsByDay = <DateTime, List<ReportSession>>{};
    for (final session in sessions) {
      final day = session.startedAt.startOfDay;
      final sessionItems = List.of(
        itemsBySession[session.id] ?? const <SessionItem>[],
      )..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

      final exercises = <ReportExercise>[];
      for (final item in sessionItems) {
        final exercise = exercisesById[item.exerciseId];
        if (exercise == null) continue;
        final itemSets = List.of(setsByItem[item.id] ?? const <WorkoutSet>[])
          ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
        exercises.add(
          ReportExercise(
            name: exercise.name,
            sets: [
              for (final s in itemSets)
                ReportSet(weight: s.weight, reps: s.reps, isWarmup: s.isWarmup),
            ],
          ),
        );
      }

      sessionsByDay
          .putIfAbsent(day, () => [])
          .add(
            ReportSession(
              startedAt: session.startedAt,
              endedAt: session.endedAt,
              bodyweightSnapshot: session.bodyweightSnapshot,
              unit: session.unitSnapshot,
              exercises: exercises,
            ),
          );
    }

    final foodsByDay = <DateTime, List<ReportFoodEntry>>{};
    for (final entry in foodEntries) {
      final food = foodsById[entry.foodId];
      if (food == null) continue;
      final day = entry.date.startOfDay;
      foodsByDay
          .putIfAbsent(day, () => [])
          .add(
            ReportFoodEntry(
              foodName: food.name,
              servingLabel: food.servingLabel,
              quantity: entry.quantity,
              calories: food.calories,
              proteinG: food.proteinG,
              mealType: entry.mealType,
            ),
          );
    }

    final allDays = {...sessionsByDay.keys, ...foodsByDay.keys};
    final days = [
      for (final day in allDays)
        ReportDay(
          date: day,
          sessions: sessionsByDay[day] ?? const [],
          foods: foodsByDay[day] ?? const [],
        ),
    ];
    return buildReadableReport(days);
  }
}
