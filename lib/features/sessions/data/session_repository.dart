import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../domain/session_logic.dart';
import '../domain/session_view.dart';
import '../../training/data/training_repository.dart' show parseAlternatives;
import '../../training/domain/models.dart';
import '../../training/domain/variety.dart';

/// Data-layer access to workout sessions, their exercises and sets.
class SessionRepository {
  SessionRepository(this._db);

  final AppDatabase _db;

  /// Starts a session on [date] (may be in the past — backdating). Snapshots
  /// the [unit] and optional [bodyweight] per data-rule #1. When [templateId]
  /// is given, its exercises are copied in as session items.
  Future<int> startSession({
    int? templateId,
    required DateTime date,
    Unit unit = Unit.kg,
    double? bodyweight,
  }) {
    final startedAt = _atDate(date);
    return _db.transaction(() async {
      final sessionId = await _db
          .into(_db.sessions)
          .insert(
            SessionsCompanion.insert(
              startedAt: startedAt,
              unitSnapshot: unit,
              bodyweightSnapshot: Value(bodyweight),
              templateId: Value(templateId),
            ),
          );
      if (templateId != null) {
        final templateItems =
            await (_db.select(_db.templateItems)
                  ..where((t) => t.templateId.equals(templateId))
                  ..orderBy([(t) => OrderingTerm(expression: t.orderIndex)]))
                .get();
        // Variety: this session's pick for each slot (2 accessories rotate
        // to an alternative each time the routine is done).
        final done =
            await (_db.select(_db.sessions)..where(
                  (t) =>
                      t.templateId.equals(templateId) & t.endedAt.isNotNull(),
                ))
                .get();
        final picks = exercisesForSession(
          RoutinePlan(
            id: templateId,
            name: '',
            items: [
              for (final ti in templateItems)
                RoutineItemPlan(
                  exerciseId: ti.exerciseId,
                  alternatives: parseAlternatives(ti.alternatives),
                ),
            ],
          ),
          done.length,
        );
        // picks[i] is the exercise chosen for templateItems[i]; the slot's
        // superset grouping carries over to the workout.
        var order = 0;
        for (var i = 0; i < picks.length; i++) {
          await _db
              .into(_db.sessionItems)
              .insert(
                SessionItemsCompanion.insert(
                  sessionId: sessionId,
                  exerciseId: picks[i],
                  orderIndex: order++,
                  supersetGroup: Value(
                    i < templateItems.length
                        ? templateItems[i].supersetGroup
                        : null,
                  ),
                ),
              );
        }
      }
      return sessionId;
    });
  }

  DateTime _atDate(DateTime date) {
    final now = DateTime.now();
    return DateTime(
      date.year,
      date.month,
      date.day,
      now.hour,
      now.minute,
      now.second,
    );
  }

  Stream<Session?> watchSession(int id) => (_db.select(
    _db.sessions,
  )..where((t) => t.id.equals(id))).watchSingleOrNull();

  Future<Session?> getSession(int id) => (_db.select(
    _db.sessions,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<List<SessionItemView>> watchItems(int sessionId) {
    final query =
        _db.select(_db.sessionItems).join([
            innerJoin(
              _db.exercises,
              _db.exercises.id.equalsExp(_db.sessionItems.exerciseId),
            ),
          ])
          ..where(_db.sessionItems.sessionId.equals(sessionId))
          ..orderBy([OrderingTerm(expression: _db.sessionItems.orderIndex)]);
    return query.watch().map(
      (rows) => rows
          .map(
            (r) => SessionItemView(
              item: r.readTable(_db.sessionItems),
              exercise: r.readTable(_db.exercises),
            ),
          )
          .toList(),
    );
  }

  Stream<List<WorkoutSet>> watchSets(int sessionItemId) {
    return (_db.select(_db.sets)
          ..where((t) => t.sessionItemId.equals(sessionItemId))
          ..orderBy([(t) => OrderingTerm(expression: t.setNumber)]))
        .watch();
  }

  Future<int> addExercise(int sessionId, int exerciseId) async {
    final maxOrder = _db.sessionItems.orderIndex.max();
    final row =
        await (_db.selectOnly(_db.sessionItems)
              ..addColumns([maxOrder])
              ..where(_db.sessionItems.sessionId.equals(sessionId)))
            .getSingleOrNull();
    final next = (row?.read(maxOrder) ?? -1) + 1;
    return _db
        .into(_db.sessionItems)
        .insert(
          SessionItemsCompanion.insert(
            sessionId: sessionId,
            exerciseId: exerciseId,
            orderIndex: next,
          ),
        );
  }

  /// Swaps the exercise in a session slot (e.g. a stalled lift → a similar
  /// one). Only for slots with no sets logged yet, so history stays truthful.
  Future<bool> swapExercise(int sessionItemId, int newExerciseId) async {
    final logged =
        await (_db.select(_db.sets)
              ..where((t) => t.sessionItemId.equals(sessionItemId))
              ..limit(1))
            .getSingleOrNull();
    if (logged != null) return false;
    await (_db.update(
      _db.sessionItems,
    )..where((t) => t.id.equals(sessionItemId))).write(
      SessionItemsCompanion(
        exerciseId: Value(newExerciseId),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return true;
  }

  /// Saves superset group numbers ({sessionItemId: group or null}).
  Future<void> setSupersetGroups(Map<int, int?> groups) =>
      _db.transaction(() async {
        for (final MapEntry(key: id, value: g) in groups.entries) {
          await (_db.update(
            _db.sessionItems,
          )..where((t) => t.id.equals(id))).write(
            SessionItemsCompanion(
              supersetGroup: Value(g),
              updatedAt: Value(DateTime.now()),
            ),
          );
        }
      });

  Future<int> removeItem(int sessionItemId) => (_db.delete(
    _db.sessionItems,
  )..where((t) => t.id.equals(sessionItemId))).go();

  Future<int> addSet(
    int sessionItemId, {
    required double weight,
    required int reps,
    double? rpe,
    int? restSec,
    bool isWarmup = false,
  }) async {
    final existing = await (_db.select(
      _db.sets,
    )..where((t) => t.sessionItemId.equals(sessionItemId))).get();
    return _db
        .into(_db.sets)
        .insert(
          SetsCompanion.insert(
            sessionItemId: sessionItemId,
            setNumber: nextSetNumber(existing),
            weight: Value(weight),
            reps: Value(reps),
            rpe: Value(rpe),
            restSec: Value(restSec),
            isWarmup: Value(isWarmup),
          ),
        );
  }

  Future<void> updateSet(
    int setId, {
    double? weight,
    int? reps,
    double? rpe,
    bool? isWarmup,
  }) => (_db.update(_db.sets)..where((t) => t.id.equals(setId))).write(
    SetsCompanion(
      weight: weight == null ? const Value.absent() : Value(weight),
      reps: reps == null ? const Value.absent() : Value(reps),
      rpe: rpe == null ? const Value.absent() : Value(rpe),
      isWarmup: isWarmup == null ? const Value.absent() : Value(isWarmup),
      updatedAt: Value(DateTime.now()),
    ),
  );

  Future<int> deleteSet(int setId) =>
      (_db.delete(_db.sets)..where((t) => t.id.equals(setId))).go();

  /// Every working (non-warm-up) set ever logged for [exerciseId], except
  /// [excludeSetId] — what a new set has to beat to be a PR.
  Future<List<({double weight, int reps})>> previousWorkingSets(
    int exerciseId, {
    int? excludeSetId,
  }) async {
    final rows =
        await (_db.select(_db.sets).join([
              innerJoin(
                _db.sessionItems,
                _db.sessionItems.id.equalsExp(_db.sets.sessionItemId),
              ),
            ])..where(
              _db.sessionItems.exerciseId.equals(exerciseId) &
                  _db.sets.isWarmup.equals(false),
            ))
            .get();
    return [
      for (final r in rows)
        if (r.readTable(_db.sets).id != excludeSetId)
          (
            weight: r.readTable(_db.sets).weight,
            reps: r.readTable(_db.sets).reps,
          ),
    ];
  }

  /// Undo for [deleteSet]: puts the exact row back (same id and values).
  Future<void> restoreSet(WorkoutSet set) => _db.into(_db.sets).insert(set);

  /// Marks a session finished. Keeps the session on its original day.
  Future<void> finishSession(int id, {String? notes}) async {
    final session = await getSession(id);
    if (session == null) return;
    await (_db.update(_db.sessions)..where((t) => t.id.equals(id))).write(
      SessionsCompanion(
        // Re-finishing an already-finished workout (Edit / add sets) keeps
        // its original end time, so its duration isn't rewritten.
        endedAt: session.endedAt != null
            ? const Value.absent()
            : Value(endTimeFor(session.startedAt)),
        notes: notes == null ? const Value.absent() : Value(notes),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<int> deleteSession(int id) =>
      (_db.delete(_db.sessions)..where((t) => t.id.equals(id))).go();

  /// Moves a session to a new day, preserving the time-of-day on both
  /// startedAt and (if set) endedAt.
  Future<void> updateSessionDate(int id, DateTime date) async {
    final session = await getSession(id);
    if (session == null) return;
    final t = session.startedAt;
    final newStarted = DateTime(
      date.year,
      date.month,
      date.day,
      t.hour,
      t.minute,
      t.second,
    );
    Value<DateTime?> newEnded = const Value.absent();
    final e = session.endedAt;
    if (e != null) {
      var candidate = DateTime(
        date.year,
        date.month,
        date.day,
        e.hour,
        e.minute,
        e.second,
      );
      if (candidate.isBefore(newStarted)) candidate = newStarted;
      newEnded = Value(candidate);
    }
    await (_db.update(_db.sessions)..where((t) => t.id.equals(id))).write(
      SessionsCompanion(
        startedAt: Value(newStarted),
        endedAt: newEnded,
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> updateNotes(int id, String? notes) =>
      (_db.update(_db.sessions)..where((t) => t.id.equals(id))).write(
        SessionsCompanion(
          notes: Value(notes),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// The workout currently being logged: unfinished and created in the last
  /// [window] (created, not started — a backdated session has an old start
  /// date but is still "in progress" while you log it). Older unfinished
  /// sessions are abandoned, not active.
  Stream<Session?> watchActiveSession({
    Duration window = const Duration(hours: 12),
  }) {
    final since = DateTime.now().subtract(window);
    return (_db.select(_db.sessions)
          ..where(
            (t) => t.endedAt.isNull() & t.createdAt.isBiggerThanValue(since),
          )
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
          ])
          ..limit(1))
        .watchSingleOrNull();
  }

  /// Marks abandoned workouts as finished so they show in history, stats and
  /// progression. UPDATE-ONLY — never deletes anything. Touches a session
  /// only if it is unfinished, was created more than 24 h before [now] (so
  /// the workout in progress is never affected), and has at least one logged
  /// set; its end becomes the time of its last set (never before its start).
  /// Idempotent: a finished session no longer matches, so re-running is a
  /// no-op. Returns how many sessions were finished.
  Future<int> finishAbandonedSessions({DateTime? now}) {
    final cutoff = (now ?? DateTime.now()).subtract(const Duration(hours: 24));
    const lastSet =
        '(SELECT MAX(st.created_at) FROM sets st '
        'JOIN session_items si ON st.session_item_id = si.id '
        'WHERE si.session_id = sessions.id)';
    return _db.customUpdate(
      'UPDATE sessions SET ended_at = MAX(started_at, $lastSet) '
      'WHERE ended_at IS NULL AND created_at < ? AND $lastSet IS NOT NULL',
      variables: [Variable<DateTime>(cutoff)],
      updates: {_db.sessions},
      updateKind: UpdateKind.update,
    );
  }

  /// Finished sessions (endedAt set), newest first — powers history/calendar.
  Stream<List<Session>> watchCompletedSessions() =>
      (_db.select(_db.sessions)
            ..where((t) => t.endedAt.isNotNull())
            ..orderBy([
              (t) => OrderingTerm(
                expression: t.startedAt,
                mode: OrderingMode.desc,
              ),
            ]))
          .watch();

  /// Every set logged in a session (across all its exercises).
  Stream<List<WorkoutSet>> watchSetsForSession(int sessionId) {
    final query = _db.select(_db.sets).join([
      innerJoin(
        _db.sessionItems,
        _db.sessionItems.id.equalsExp(_db.sets.sessionItemId),
      ),
    ])..where(_db.sessionItems.sessionId.equals(sessionId));
    return query.watch().map(
      (rows) => rows.map((r) => r.readTable(_db.sets)).toList(),
    );
  }

  /// Suggested next set: last set in this item → most recent history for the
  /// exercise (other sessions) → unit default.
  Future<SetSuggestion> suggestNextSet({
    required int sessionItemId,
    required int exerciseId,
    required int currentSessionId,
    required Unit unit,
  }) async {
    final lastInItem =
        await (_db.select(_db.sets)
              ..where((t) => t.sessionItemId.equals(sessionItemId))
              ..orderBy([
                (t) => OrderingTerm(
                  expression: t.setNumber,
                  mode: OrderingMode.desc,
                ),
              ])
              ..limit(1))
            .getSingleOrNull();

    SetSuggestion? history;
    final query =
        _db.select(_db.sets).join([
            innerJoin(
              _db.sessionItems,
              _db.sessionItems.id.equalsExp(_db.sets.sessionItemId),
            ),
            innerJoin(
              _db.sessions,
              _db.sessions.id.equalsExp(_db.sessionItems.sessionId),
            ),
          ])
          ..where(
            _db.sessionItems.exerciseId.equals(exerciseId) &
                _db.sessionItems.sessionId.equals(currentSessionId).not() &
                _db.sets.isWarmup.equals(false),
          )
          ..orderBy([
            OrderingTerm(
              expression: _db.sessions.startedAt,
              mode: OrderingMode.desc,
            ),
            OrderingTerm(
              expression: _db.sets.setNumber,
              mode: OrderingMode.desc,
            ),
          ])
          ..limit(1);
    final row = await query.getSingleOrNull();
    if (row != null) {
      final s = row.readTable(_db.sets);
      history = SetSuggestion(s.weight, s.reps);
    }

    return suggestNext(
      lastInItem: lastInItem,
      lastHistory: history,
      unit: unit,
    );
  }
}
