import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/sessions/data/session_repository.dart';

/// Bug 1: workouts left unfinished vanished from history. The fix finishes
/// them — update-only, never deleting anything.
void main() {
  late AppDatabase db;
  late SessionRepository repo;
  late int exerciseId;
  final now = DateTime(2026, 11, 20, 12);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = SessionRepository(db);
    exerciseId = (await (db.select(db.exercises)..limit(1)).getSingle()).id;
  });
  tearDown(() => db.close());

  /// A session created at [created]; [setTimes] are its logged sets' times.
  /// [withItem] adds an exercise even when there are no sets.
  Future<int> addSession(
    DateTime created, {
    List<DateTime> setTimes = const [],
    bool withItem = false,
    DateTime? endedAt,
  }) async {
    final id = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            startedAt: created,
            unitSnapshot: Unit.kg,
            createdAt: Value(created),
            updatedAt: Value(created),
            endedAt: Value(endedAt),
          ),
        );
    if (withItem || setTimes.isNotEmpty) {
      final itemId = await db
          .into(db.sessionItems)
          .insert(
            SessionItemsCompanion.insert(
              sessionId: id,
              exerciseId: exerciseId,
              orderIndex: 0,
            ),
          );
      for (var i = 0; i < setTimes.length; i++) {
        await db
            .into(db.sets)
            .insert(
              SetsCompanion.insert(
                sessionItemId: itemId,
                setNumber: i + 1,
                weight: const Value(60),
                reps: const Value(8),
                createdAt: Value(setTimes[i]),
              ),
            );
      }
    }
    return id;
  }

  Future<Session> get(int id) =>
      (db.select(db.sessions)..where((s) => s.id.equals(id))).getSingle();

  Future<({int sessions, int items, int sets})> counts() async => (
    sessions: (await db.select(db.sessions).get()).length,
    items: (await db.select(db.sessionItems).get()).length,
    sets: (await db.select(db.sets).get()).length,
  );

  test('old unfinished session with sets → finished at its last set', () async {
    final start = now.subtract(const Duration(days: 3));
    final lastSet = start.add(const Duration(minutes: 47));
    final id = await addSession(
      start,
      setTimes: [start.add(const Duration(minutes: 5)), lastSet],
    );

    expect(await repo.finishAbandonedSessions(now: now), 1);
    expect((await get(id)).endedAt, lastSet);
    expect(await db.completedSessionCount(), 1);
  });

  test('empty sessions are untouched and never deleted', () async {
    final old = now.subtract(const Duration(days: 3));
    final noItems = await addSession(old);
    final itemNoSets = await addSession(old, withItem: true);
    final before = await counts();

    expect(await repo.finishAbandonedSessions(now: now), 0);
    expect((await get(noItems)).endedAt, isNull);
    expect((await get(itemNoSets)).endedAt, isNull);
    expect(await counts(), before);
  });

  test('a recent (active) workout is untouched, even with sets', () async {
    final created = now.subtract(const Duration(hours: 23));
    final id = await addSession(
      created,
      setTimes: [created.add(const Duration(minutes: 10))],
    );

    expect(await repo.finishAbandonedSessions(now: now), 0);
    expect((await get(id)).endedAt, isNull);
  });

  test('already-finished sessions keep their end time', () async {
    final start = now.subtract(const Duration(days: 5));
    final ended = start.add(const Duration(hours: 1, minutes: 15));
    final id = await addSession(
      start,
      setTimes: [start.add(const Duration(minutes: 30))],
      endedAt: ended,
    );

    expect(await repo.finishAbandonedSessions(now: now), 0);
    expect((await get(id)).endedAt, ended);
  });

  test('running twice is a no-op the second time', () async {
    final start = now.subtract(const Duration(days: 2));
    await addSession(start, setTimes: [start.add(const Duration(minutes: 20))]);
    await addSession(start); // empty
    await addSession(now.subtract(const Duration(hours: 2)), setTimes: [now]);

    expect(await repo.finishAbandonedSessions(now: now), 1);
    final afterFirst = [
      for (final s in await db.select(db.sessions).get()) (s.id, s.endedAt),
    ];
    final countsAfterFirst = await counts();

    expect(await repo.finishAbandonedSessions(now: now), 0);
    expect([
      for (final s in await db.select(db.sessions).get()) (s.id, s.endedAt),
    ], afterFirst);
    expect(await counts(), countsAfterFirst);
  });

  test('bug 4: re-finishing a finished workout keeps its end time', () async {
    final start = now.subtract(const Duration(days: 4));
    final ended = start.add(const Duration(minutes: 55));
    final id = await addSession(start, endedAt: ended);

    await repo.finishSession(id); // "Edit / add sets" → Finish
    expect((await get(id)).endedAt, ended);
  });

  test('finishing an in-progress workout still sets its end time', () async {
    final id = await addSession(DateTime.now());
    await repo.finishSession(id);
    expect((await get(id)).endedAt, isNotNull);
  });

  test('end is never before the start (backdated session)', () async {
    // Created 3 days ago but backdated to start 10 days ago; the set's
    // time is after the start, so it's used as-is.
    final created = now.subtract(const Duration(days: 3));
    final id = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            startedAt: now.subtract(const Duration(days: 10)),
            unitSnapshot: Unit.kg,
            createdAt: Value(created),
          ),
        );
    final itemId = await db
        .into(db.sessionItems)
        .insert(
          SessionItemsCompanion.insert(
            sessionId: id,
            exerciseId: exerciseId,
            orderIndex: 0,
          ),
        );
    await db
        .into(db.sets)
        .insert(
          SetsCompanion.insert(
            sessionItemId: itemId,
            setNumber: 1,
            createdAt: Value(created),
          ),
        );

    await repo.finishAbandonedSessions(now: now);
    final s = await get(id);
    expect(s.endedAt, isNotNull);
    expect(s.endedAt!.isBefore(s.startedAt), isFalse);
  });
}
