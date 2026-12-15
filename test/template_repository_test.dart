import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/templates/data/template_repository.dart';

void main() {
  late AppDatabase db;
  late TemplateRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = TemplateRepository(db);
  });
  tearDown(() => db.close());

  Future<List<int>> seededExerciseIds(int n) async {
    final ids = <int>[];
    for (var i = 0; i < n; i++) {
      ids.add(
        await db
            .into(db.exercises)
            .insert(
              ExercisesCompanion.insert(
                name: 'Ex $i',
                primaryMuscles: const [Muscle.chest],
                equipment: Equipment.barbell,
                movementPattern: MovementPattern.horizontalPush,
                difficulty: Difficulty.beginner,
              ),
            ),
      );
    }
    return ids;
  }

  test('create → add items → items come back ordered with targets', () async {
    final ex = await seededExerciseIds(3);
    final templateId = await repo.createTemplate(
      name: 'Push A',
      splitType: SplitType.ppl,
    );

    await repo.addItem(templateId, ex[0]);
    await repo.addItem(templateId, ex[1], targetSets: 5, targetReps: 5);
    await repo.addItem(templateId, ex[2]);

    final items = await repo.watchItems(templateId).first;
    expect(items.map((i) => i.exercise.name), ['Ex 0', 'Ex 1', 'Ex 2']);
    expect(items.map((i) => i.item.orderIndex), [0, 1, 2]);
    expect(items[1].item.targetSets, 5);
    expect(items[1].item.targetReps, 5);

    final summaries = await repo.watchSummaries().first;
    expect(summaries.single.itemCount, 3);
  });

  test('reorder persists a new order', () async {
    final ex = await seededExerciseIds(3);
    final id = await repo.createTemplate(
      name: 'T',
      splitType: SplitType.custom,
    );
    await repo.addItem(id, ex[0]);
    await repo.addItem(id, ex[1]);
    await repo.addItem(id, ex[2]);

    var items = await repo.watchItems(id).first;
    final reversed = items.reversed.map((i) => i.item.id).toList();
    await repo.reorderItems(reversed);

    items = await repo.watchItems(id).first;
    expect(items.map((i) => i.exercise.name), ['Ex 2', 'Ex 1', 'Ex 0']);
    expect(items.map((i) => i.item.orderIndex), [0, 1, 2]);
  });

  test('updateTargets edits only the given item', () async {
    final ex = await seededExerciseIds(1);
    final id = await repo.createTemplate(
      name: 'T',
      splitType: SplitType.custom,
    );
    final itemId = await repo.addItem(id, ex[0]);

    await repo.updateTargets(itemId, targetSets: 8);
    final item = (await repo.watchItems(id).first).single.item;
    expect(item.targetSets, 8);
    expect(item.targetReps, 10); // unchanged default
  });

  test('deleting a template cascades its items', () async {
    final ex = await seededExerciseIds(2);
    final id = await repo.createTemplate(
      name: 'T',
      splitType: SplitType.custom,
    );
    await repo.addItem(id, ex[0]);
    await repo.addItem(id, ex[1]);

    await repo.deleteTemplate(id);
    expect(await repo.watchItems(id).first, isEmpty);
    expect(await db.select(db.templateItems).get(), isEmpty);
  });
}
