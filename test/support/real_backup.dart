import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

/// A real backup exported from the user's phone, used as a fixture so
/// data-safety tests run against actual history, not toy rows.
class RealBackup {
  const RealBackup(this.label, this.path, {required this.completedSessions});

  final String label;
  final String path;

  /// Finished sessions after upgrading to the latest schema (the v4 step
  /// finishes abandoned sessions that have exercises).
  final int completedSessions;

  /// Finished sessions in the file itself (what a plain restore gives).
  int get completedInFile =>
      readTables()['sessions']!.where((s) => s['ended_at'] != null).length;

  String readJson() => File(path).readAsStringSync();

  int get schemaVersion =>
      (jsonDecode(readJson()) as Map<String, dynamic>)['schemaVersion'] as int;

  /// `tables`: table name → list of raw column maps.
  Map<String, List<Map<String, Object?>>> readTables() {
    final decoded = jsonDecode(readJson()) as Map<String, dynamic>;
    return {
      for (final MapEntry(:key, :value)
          in (decoded['tables'] as Map<String, dynamic>).entries)
        key: [
          for (final row in value as List) (row as Map).cast<String, Object?>(),
        ],
    };
  }
}

/// Both real backups. Every data-safety test runs against each of them.
const realBackups = [
  // 27 Sep 2026, schema v1: 68 sessions — 55 finished, 2 abandoned with
  // exercises (6, 33), 11 empty. No food tables.
  RealBackup(
    'Sept 27 (v1)',
    'test/fixtures/backup_v1_real.json',
    completedSessions: 57,
  ),
  // 2 Oct 2026, schema v2: 71 sessions — 56 finished, 3 abandoned with
  // exercises (6, 33, 70), 12 empty. 40 food entries.
  RealBackup(
    'Oct 2 (v2)',
    'test/fixtures/backup_v2_real.json',
    completedSessions: 59,
  ),
];

/// Inserts raw backup rows with plain SQL via [execute], so it works against
/// ANY schema version — e.g. `schema.rawDatabase.execute` for an old-version
/// file, or `db.customStatement` for the live database.
Future<void> insertRawRows(
  Map<String, List<Map<String, Object?>>> tables,
  FutureOr<void> Function(String sql, List<Object?> args) execute,
) async {
  for (final MapEntry(key: table, value: rows) in tables.entries) {
    for (final row in rows) {
      final cols = row.keys.toList();
      await execute(
        'INSERT INTO "$table" (${cols.map((c) => '"$c"').join(', ')}) '
        'VALUES (${List.filled(cols.length, '?').join(', ')})',
        [for (final c in cols) row[c]],
      );
    }
  }
}

/// Asserts every row in [expected] still exists in [db] with the same value
/// for every original column. Columns added by later migrations are ignored;
/// extra rows (e.g. newly seeded built-ins) are allowed.
Future<void> expectRowsPreserved(
  DatabaseConnectionUser db,
  Map<String, List<Map<String, Object?>>> expected,
) async {
  for (final MapEntry(key: table, value: rows) in expected.entries) {
    final actual = {
      for (final r in await db.customSelect('SELECT * FROM "$table"').get())
        r.data['id']: r.data,
    };
    for (final row in rows) {
      final got = actual[row['id']];
      expect(got, isNotNull, reason: '$table row ${row['id']} missing');
      // Approved change (2026-10-02): custom foods saved without calories get
      // estimated nutrition filled in. Only those columns, only those rows.
      final filledFood =
          table == 'foods' && row['is_custom'] == 1 && row['calories'] == null;
      for (final MapEntry(:key, :value) in row.entries) {
        if (filledFood &&
            const {
              'calories',
              'protein_g',
              'carbs_g',
              'fat_g',
              'updated_at',
            }.contains(key)) {
          continue;
        }
        expect(got![key], value, reason: '$table.$key (id ${row['id']})');
      }
    }
  }
}
