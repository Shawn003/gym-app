import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

// Enum types + converters referenced by the generated `database.g.dart` part.
import 'converters.dart';
import 'enums.dart';
import 'migrations.dart';
import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Profiles,
    Exercises,
    Templates,
    TemplateItems,
    Sessions,
    SessionItems,
    Sets,
    BodyMetrics,
    Foods,
    FoodEntries,
    DailySteps,
    CardioSessions,
    LibraryChanges,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Production constructor opens the on-device SQLite file. Tests can inject
  /// an in-memory executor: `AppDatabase(NativeDatabase.memory())`.
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  static QueryExecutor _open() => driftDatabase(
    name: 'gym_tracker',
    // Native (Android/iOS/desktop): stores `gym_tracker.sqlite` in the app
    // documents dir. The web options are only used when running in a
    // browser (dev preview) — they point at the WASM assets in `web/`.
    native: const DriftNativeOptions(),
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
    ),
  );

  @override
  int get schemaVersion => 11;

  @override
  MigrationStrategy get migration => buildMigrationStrategy(this);

  /// Number of COMPLETED sessions (endedAt set). Drives feature gating.
  Future<int> completedSessionCount() async {
    final count = countAll();
    final query = selectOnly(sessions)
      ..addColumns([count])
      ..where(sessions.endedAt.isNotNull());
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Reactive variant — the gate UI updates the instant a workout is finished.
  Stream<int> watchCompletedSessionCount() {
    final count = countAll();
    final query = selectOnly(sessions)
      ..addColumns([count])
      ..where(sessions.endedAt.isNotNull());
    return query.watchSingle().map((row) => row.read(count) ?? 0);
  }

  /// Count of exercises currently in the catalogue (used by the seed guard).
  Future<int> exerciseCount() async {
    final count = countAll();
    final query = selectOnly(exercises)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Count of foods currently in the catalogue (used by the seed guard).
  Future<int> foodCount() async {
    final count = countAll();
    final query = selectOnly(foods)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }
}
