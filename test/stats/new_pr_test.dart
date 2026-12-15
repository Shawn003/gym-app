import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/sessions/data/session_repository.dart';
import 'package:gym_tracker/features/stats/domain/new_pr.dart';

void main() {
  const history = [
    (weight: 100.0, reps: 5),
    (weight: 95.0, reps: 8),
    (weight: 60.0, reps: 12),
  ];

  NewPr? pr(
    double w,
    int r, {
    bool warmup = false,
    List<({double weight, int reps})> prev = history,
  }) => newPrFor(weight: w, reps: r, isWarmup: warmup, previous: prev);

  test('heavier than ever → heaviest PR', () {
    expect(pr(102.5, 3)?.kind, PrKind.heaviest);
  });

  test('more reps at a known weight → estimated-1RM PR', () {
    // Epley: 100×7 ≈ 123.3 beats the best so far (95×8 ≈ 120.3).
    expect(pr(100, 7)?.kind, PrKind.e1rm);
  });

  test('matching or below your best → no PR', () {
    expect(pr(100, 5), isNull);
    expect(pr(95, 7), isNull);
  });

  test('warm-ups, empty sets and a first-ever set never celebrate', () {
    expect(pr(150, 5, warmup: true), isNull);
    expect(pr(0, 10), isNull);
    expect(pr(100, 0), isNull);
    expect(pr(60, 10, prev: const []), isNull);
  });

  test('previousWorkingSets: same exercise only, no warm-ups, excludes the '
      'new set', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SessionRepository(db);
    final ex = await (db.select(db.exercises)..limit(2)).get();
    final sessionId = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            startedAt: DateTime(2026, 11, 20, 9),
            unitSnapshot: Unit.kg,
          ),
        );
    Future<int> item(int exerciseId, int order) => db
        .into(db.sessionItems)
        .insert(
          SessionItemsCompanion.insert(
            sessionId: sessionId,
            exerciseId: exerciseId,
            orderIndex: order,
          ),
        );
    final a = await item(ex[0].id, 0);
    final b = await item(ex[1].id, 1);
    await repo.addSet(a, weight: 40, reps: 10, isWarmup: true);
    await repo.addSet(a, weight: 80, reps: 8);
    await repo.addSet(b, weight: 200, reps: 5); // other exercise
    final newId = await repo.addSet(a, weight: 85, reps: 6);

    final prev = await repo.previousWorkingSets(ex[0].id, excludeSetId: newId);
    expect(prev, [(weight: 80.0, reps: 8)]);
    expect(
      newPrFor(weight: 85, reps: 6, isWarmup: false, previous: prev)?.kind,
      PrKind.heaviest,
    );
  });
}
