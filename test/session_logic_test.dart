import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/sessions/data/session_repository.dart';
import 'package:gym_tracker/features/sessions/domain/session_logic.dart';

WorkoutSet mkSet({
  int setNumber = 1,
  double weight = 100,
  int reps = 5,
  bool isWarmup = false,
}) => WorkoutSet(
  id: setNumber,
  sessionItemId: 1,
  setNumber: setNumber,
  weight: weight,
  reps: reps,
  rpe: null,
  restSec: null,
  isWarmup: isWarmup,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

void main() {
  group('pure session logic', () {
    test('nextSetNumber', () {
      expect(nextSetNumber([]), 1);
      expect(nextSetNumber([mkSet(setNumber: 1), mkSet(setNumber: 2)]), 3);
      // Gap-tolerant: highest + 1.
      expect(nextSetNumber([mkSet(setNumber: 1), mkSet(setNumber: 5)]), 6);
    });

    test('suggestNext prefers last-in-item, then history, then default', () {
      final last = mkSet(weight: 80, reps: 8);
      expect(
        suggestNext(lastInItem: last, unit: Unit.kg),
        const SetSuggestion(80, 8),
      );

      expect(
        suggestNext(lastHistory: const SetSuggestion(60, 10), unit: Unit.kg),
        const SetSuggestion(60, 10),
      );

      expect(suggestNext(unit: Unit.kg), const SetSuggestion(20, 10));
      expect(suggestNext(unit: Unit.lb), const SetSuggestion(45, 10));
    });

    test('workingVolume excludes warm-ups', () {
      final sets = [
        mkSet(weight: 60, reps: 10, isWarmup: true), // ignored
        mkSet(weight: 100, reps: 5),
        mkSet(weight: 100, reps: 5),
      ];
      expect(workingVolume(sets), 1000);
    });

    test('endTimeFor keeps a backdated session on its own day', () {
      final started = DateTime(2026, 7, 2, 9, 0);
      final ended = endTimeFor(started);
      expect(ended.year, 2026);
      expect(ended.month, 7);
      expect(ended.day, 2);
      expect(ended.isBefore(started), isFalse);
    });
  });

  group('SessionRepository prefill (DB)', () {
    test('suggests last set from history for the same exercise', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final exId = await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              name: 'Squat',
              primaryMuscles: const [Muscle.quads],
              equipment: Equipment.barbell,
              movementPattern: MovementPattern.squat,
              difficulty: Difficulty.intermediate,
            ),
          );

      // Past session with a working set at 100x5.
      final pastSession = await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              startedAt: DateTime(2026, 6, 1),
              unitSnapshot: Unit.kg,
            ),
          );
      final pastItem = await db
          .into(db.sessionItems)
          .insert(
            SessionItemsCompanion.insert(
              sessionId: pastSession,
              exerciseId: exId,
              orderIndex: 0,
            ),
          );
      await db
          .into(db.sets)
          .insert(
            SetsCompanion.insert(
              sessionItemId: pastItem,
              setNumber: 1,
              weight: const Value(100),
              reps: const Value(5),
            ),
          );

      // New empty session/item for the same exercise.
      final newSession = await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              startedAt: DateTime(2026, 6, 8),
              unitSnapshot: Unit.kg,
            ),
          );
      final newItem = await db
          .into(db.sessionItems)
          .insert(
            SessionItemsCompanion.insert(
              sessionId: newSession,
              exerciseId: exId,
              orderIndex: 0,
            ),
          );

      final suggestion = await SessionRepository(db).suggestNextSet(
        sessionItemId: newItem,
        exerciseId: exId,
        currentSessionId: newSession,
        unit: Unit.kg,
      );
      expect(suggestion, const SetSuggestion(100, 5));
    });

    test(
      'startSession copies template items and snapshots unit/bodyweight',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = SessionRepository(db);

        final exId = await db
            .into(db.exercises)
            .insert(
              ExercisesCompanion.insert(
                name: 'Bench',
                primaryMuscles: const [Muscle.chest],
                equipment: Equipment.barbell,
                movementPattern: MovementPattern.horizontalPush,
                difficulty: Difficulty.intermediate,
              ),
            );
        final templateId = await db
            .into(db.templates)
            .insert(
              TemplatesCompanion.insert(name: 'Push', splitType: SplitType.ppl),
            );
        await db
            .into(db.templateItems)
            .insert(
              TemplateItemsCompanion.insert(
                templateId: templateId,
                exerciseId: exId,
                orderIndex: 0,
              ),
            );

        final sessionId = await repo.startSession(
          templateId: templateId,
          date: DateTime(2026, 7, 2),
          bodyweight: 82.5,
        );

        final session = await repo.getSession(sessionId);
        expect(session!.startedAt.day, 2);
        expect(session.startedAt.month, 7);
        expect(session.unitSnapshot, Unit.kg);
        expect(session.bodyweightSnapshot, 82.5);

        final items = await repo.watchItems(sessionId).first;
        expect(items.single.exercise.name, 'Bench');
      },
    );

    test(
      'updateSessionDate moves the day, keeps endedAt on that day',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = SessionRepository(db);

        final id = await repo.startSession(date: DateTime(2026, 7, 2));
        await repo.finishSession(id);
        await repo.updateSessionDate(id, DateTime(2026, 6, 15));

        final s = await repo.getSession(id);
        expect(s!.startedAt.year, 2026);
        expect(s.startedAt.month, 6);
        expect(s.startedAt.day, 15);
        expect(s.endedAt!.day, 15); // endedAt followed to the new day
        expect(s.endedAt!.isBefore(s.startedAt), isFalse);
      },
    );
  });
}
