import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/activity/data/activity_repository.dart';
import 'package:gym_tracker/features/sessions/data/session_repository.dart';

/// Undo after deleting a set / cardio entry restores the exact same row.
void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('delete set → undo brings back the identical row', () async {
    final repo = SessionRepository(db);
    final ex = (await (db.select(db.exercises)..limit(1)).getSingle()).id;
    final sessionId = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            startedAt: DateTime(2026, 11, 20, 9),
            unitSnapshot: Unit.kg,
          ),
        );
    final itemId = await db
        .into(db.sessionItems)
        .insert(
          SessionItemsCompanion.insert(
            sessionId: sessionId,
            exerciseId: ex,
            orderIndex: 0,
          ),
        );
    await repo.addSet(itemId, weight: 80, reps: 8, restSec: 120);
    await repo.addSet(itemId, weight: 82.5, reps: 6, restSec: 120);
    final before = await db.select(db.sets).get();
    final second = before.last;

    await repo.deleteSet(second.id);
    expect(await db.select(db.sets).get(), hasLength(1));
    await repo.restoreSet(second);
    expect(await db.select(db.sets).get(), before);
  });

  test('delete cardio → undo brings back the identical row', () async {
    final repo = ActivityRepository(db);
    await repo.addCardio(
      date: DateTime(2026, 11, 18, 7),
      kind: CardioKind.inclineWalk,
      minutes: 30,
      intensity: CardioIntensity.moderate,
    );
    final before = await db.select(db.cardioSessions).get();

    await repo.deleteCardio(before.single.id);
    expect(await db.select(db.cardioSessions).get(), isEmpty);
    await repo.restoreCardio(before.single);
    expect(await db.select(db.cardioSessions).get(), before);
  });

  test(
    'undo after the workout itself was deleted fails cleanly (no orphan)',
    () async {
      final repo = SessionRepository(db);
      final ex = (await (db.select(db.exercises)..limit(1)).getSingle()).id;
      final sessionId = await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              startedAt: DateTime(2026, 11, 20, 9),
              unitSnapshot: Unit.kg,
              endedAt: Value(DateTime(2026, 11, 20, 10)),
            ),
          );
      final itemId = await db
          .into(db.sessionItems)
          .insert(
            SessionItemsCompanion.insert(
              sessionId: sessionId,
              exerciseId: ex,
              orderIndex: 0,
            ),
          );
      await repo.addSet(itemId, weight: 60, reps: 10);
      final set = (await db.select(db.sets).get()).single;
      await repo.deleteSet(set.id);
      await repo.deleteSession(sessionId);

      await expectLater(repo.restoreSet(set), throwsA(anything));
      expect(await db.select(db.sets).get(), isEmpty);
    },
  );
}
