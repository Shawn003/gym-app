@Tags(['real-data'])
library;

// dart format width=80
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';

import '../../support/real_backup.dart';
import 'generated/schema.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // Verifies every possible upgrade path produces exactly the schema the
    // current code expects. Snapshots live in drift_schemas/; regenerate with
    // `dart run drift_dev make-migrations` after bumping schemaVersion.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  for (final backup in realBackups) {
    test(
      '${backup.label} history survives upgrade to the latest schema',
      () async {
        final tables = backup.readTables();
        // An old-version database file with the real rows written as-is.
        final schema = await verifier.schemaAt(backup.schemaVersion);
        await insertRawRows(tables, schema.rawDatabase.execute);

        // Open with the real AppDatabase → runs every migration up to current.
        final db = AppDatabase(schema.newConnection());
        addTearDown(db.close);
        expect(
          (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
            'user_version',
          ),
          db.schemaVersion,
        );
        // Abandoned sessions are cleaned up by the v4 step (approved by the
        // user); every other row must be untouched.
        final withItems = {
          for (final i in tables['session_items']!) i['session_id'],
        };
        final abandoned = [
          for (final s in tables['sessions']!)
            if (s['ended_at'] == null) s,
        ];
        await expectRowsPreserved(db, {
          ...tables,
          'sessions': [
            for (final s in tables['sessions']!)
              if (s['ended_at'] != null) s,
          ],
        });

        final after = {
          for (final r in await db.customSelect('SELECT * FROM sessions').get())
            r.data['id']: r.data,
        };
        for (final s in abandoned) {
          if (withItems.contains(s['id'])) {
            final row = after[s['id']]!;
            expect(row['ended_at'], isNotNull, reason: 'session ${s['id']}');
            expect(
              row['ended_at'] as int,
              greaterThanOrEqualTo(row['started_at'] as int),
            );
            expect(row['started_at'], s['started_at']);
          } else {
            expect(
              after.containsKey(s['id']),
              isFalse,
              reason: 'empty session ${s['id']} should be deleted',
            );
          }
        }
        expect(await db.completedSessionCount(), backup.completedSessions);
      },
    );
  }
}
