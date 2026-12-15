import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/sessions/data/session_repository.dart';

void main() {
  test('starting a routine uses this session\'s variations', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final ex = (await db.select(db.exercises).get()).take(5).toList();
    final t = await db
        .into(db.templates)
        .insert(
          TemplatesCompanion.insert(
            name: 'Pull',
            splitType: SplitType.ppl,
            rotationIndex: const Value(0),
          ),
        );
    // Slot 0 fixed; slots 1 and 2 have one alternative each.
    for (final (i, alt) in [
      (0, null),
      (1, '${ex[3].id}'),
      (2, '${ex[4].id}'),
    ]) {
      await db
          .into(db.templateItems)
          .insert(
            TemplateItemsCompanion.insert(
              templateId: t,
              exerciseId: ex[i].id,
              orderIndex: i,
              alternatives: Value(alt),
            ),
          );
    }
    final repo = SessionRepository(db);

    Future<List<int>> start() async {
      final id = await repo.startSession(templateId: t, date: DateTime.now());
      final items = await repo.watchItems(id).first;
      await repo.finishSession(id);
      return [for (final v in items) v.exercise.id];
    }

    expect(await start(), [ex[0].id, ex[1].id, ex[2].id]); // first time
    expect(await start(), [ex[0].id, ex[3].id, ex[4].id]); // 2 switched
    expect(await start(), [ex[0].id, ex[1].id, ex[2].id]); // back again
    final sessions = await db.select(db.sessions).get();
    expect(sessions.every((s) => s.templateId == t), isTrue);
  });
}
