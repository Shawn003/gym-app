import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/sessions/data/session_repository.dart';
import 'package:gym_tracker/features/sessions/domain/superset.dart';
import 'package:gym_tracker/features/templates/data/template_repository.dart';

List<String?> labels(List<int?> groups) =>
    supersetSlots(groups).map((s) => s?.label).toList();

void main() {
  group('supersetSlots', () {
    test('consecutive items with the same group form a superset', () {
      expect(labels([null, 1, 1, null, 2, 2, 2]), [
        null,
        'A1',
        'A2',
        null,
        'B1',
        'B2',
        'B3',
      ]);
      final slots = supersetSlots([1, 1]);
      expect(slots[0]!.isLast, isFalse);
      expect(slots[1]!.isLast, isTrue);
    });

    test('a lone or separated group number means on its own', () {
      expect(labels([1, null, 1]), [null, null, null]);
      expect(labels([3]), [null]);
    });
  });

  group('linkWithNext', () {
    test('pairs two solo exercises', () {
      expect(labels(linkWithNext([null, null, null], 0)), ['A1', 'A2', null]);
    });

    test('adds the next exercise to an existing superset (tri-set)', () {
      expect(labels(linkWithNext([1, 1, null], 1)), ['A1', 'A2', 'A3']);
    });

    test('joins two supersets and never reuses another group', () {
      final g = linkWithNext([1, 1, 2, 2, 5, 5], 1);
      expect(labels(g), ['A1', 'A2', 'A3', 'A4', 'B1', 'B2']);
    });

    test('the last exercise has nothing to link to', () {
      expect(linkWithNext([null, null], 1), [null, null]);
    });
  });

  group('unlink', () {
    test('a pair falls apart into two solo exercises', () {
      expect(labels(unlink([1, 1], 0)), [null, null]);
      expect(labels(unlink([1, 1], 1)), [null, null]);
    });

    test('removing the end of a tri-set keeps the other two', () {
      expect(labels(unlink([1, 1, 1], 2)), ['A1', 'A2', null]);
      expect(labels(unlink([1, 1, 1], 0)), [null, 'A1', 'A2']);
    });

    test('removing the middle of a 4-superset leaves two pairs', () {
      expect(labels(unlink([1, 1, 1, 1, 1], 2)), [
        'A1',
        'A2',
        null,
        'B1',
        'B2',
      ]);
    });
  });

  test(
    'a routine\'s supersets carry into the workout started from it',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final ex = (await db.select(db.exercises).get()).take(3).toList();
      final t = await db
          .into(db.templates)
          .insert(
            TemplatesCompanion.insert(name: 'Push', splitType: SplitType.ppl),
          );
      final ids = <int>[];
      for (final (i, e) in ex.indexed) {
        ids.add(
          await db
              .into(db.templateItems)
              .insert(
                TemplateItemsCompanion.insert(
                  templateId: t,
                  exerciseId: e.id,
                  orderIndex: i,
                ),
              ),
        );
      }
      // Superset the first two exercises in the routine.
      await TemplateRepository(
        db,
      ).setSupersetGroups({ids[0]: 1, ids[1]: 1, ids[2]: null});

      final repo = SessionRepository(db);
      final sessionId = await repo.startSession(
        templateId: t,
        date: DateTime.now(),
      );
      final items = await repo.watchItems(sessionId).first;
      expect(labels([for (final v in items) v.item.supersetGroup]), [
        'A1',
        'A2',
        null,
      ]);

      // Undo it in the workout only — the routine keeps its superset.
      await repo.setSupersetGroups({
        items[0].item.id: null,
        items[1].item.id: null,
      });
      final after = await repo.watchItems(sessionId).first;
      expect(after.every((v) => v.item.supersetGroup == null), isTrue);
      final routine = await (db.select(
        db.templateItems,
      )..where((r) => r.templateId.equals(t))).get();
      expect(routine.where((r) => r.supersetGroup == 1).length, 2);
    },
  );

  test('old rows without a superset group stay solo', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final ex = (await db.select(db.exercises).get()).first;
    final repo = SessionRepository(db);
    final s = await repo.startSession(date: DateTime.now());
    await repo.addExercise(s, ex.id);
    final items = await repo.watchItems(s).first;
    expect(items.single.item.supersetGroup, isNull);
  });
}
