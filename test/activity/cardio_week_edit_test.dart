import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/activity/data/activity_repository.dart';
import 'package:gym_tracker/features/activity/domain/cardio_weeks.dart';
import 'package:gym_tracker/features/activity/presentation/steps_dialog.dart';

CardioSession _c(int id, DateTime date, int minutes) => CardioSession(
  createdAt: date,
  updatedAt: date,
  id: id,
  date: date,
  kind: CardioKind.walk,
  minutes: minutes,
  intensity: CardioIntensity.easy,
);

void main() {
  test('weekly totals: Monday-to-Sunday weeks, newest first', () {
    // 2026: Mon 9 Nov – Sun 15 Nov, and the week of Mon 16 Nov.
    final weeks = groupCardioByWeek([
      _c(1, DateTime(2026, 11, 9, 7), 30), // Mon 9 Nov
      _c(2, DateTime(2026, 11, 15, 7), 20), // Sun 15 Nov (same week)
      _c(3, DateTime(2026, 11, 19, 7), 25), // Thu 19 Nov (week of 16 Nov)
      _c(4, DateTime(2026, 11, 19, 18), 15), // same Thu
    ]);
    expect(weeks.map((w) => w.monday), [
      DateTime(2026, 11, 16),
      DateTime(2026, 11, 9),
    ]);
    expect((weeks[0].sessions, weeks[0].minutes), (2, 40));
    expect((weeks[1].sessions, weeks[1].minutes), (2, 50));
    expect(weeks[0].days.keys.single, DateTime(2026, 11, 19));
    expect(weeks[1].days.keys, [DateTime(2026, 11, 15), DateTime(2026, 11, 9)]);
  });

  group('DB', () {
    late AppDatabase db;
    late ActivityRepository repo;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = ActivityRepository(db);
    });
    tearDown(() => db.close());

    test('editing cardio changes that entry in place (same id)', () async {
      final id = await repo.addCardio(
        date: DateTime(2026, 11, 18, 7, 30),
        kind: CardioKind.walk,
        minutes: 20,
        intensity: CardioIntensity.easy,
      );
      await repo.updateCardio(
        id,
        date: DateTime(2026, 11, 17, 7, 30),
        kind: CardioKind.inclineWalk,
        minutes: 35,
        intensity: CardioIntensity.moderate,
      );
      final c = (await db.select(db.cardioSessions).get()).single;
      expect(c.id, id);
      expect(c.date, DateTime(2026, 11, 17, 7, 30));
      expect(c.kind, CardioKind.inclineWalk);
      expect(c.minutes, 35);
      expect(c.intensity, CardioIntensity.moderate);
    });

    test(
      'steps for a past day: saved on that day; saving again replaces',
      () async {
        final past = DateTime(2026, 11, 3);
        await repo.saveSteps(past, 7200);
        await repo.saveSteps(past, 8100);
        await repo.saveSteps(DateTime(2026, 11, 4), 5000);
        final rows = await db.select(db.dailySteps).get();
        expect(rows, hasLength(2));
        expect(
          rows.firstWhere((r) => r.date == DateTime(2026, 11, 3)).steps,
          8100,
        );
      },
    );
  });

  test('parseSteps', () {
    expect(parseSteps('8400'), 8400);
    expect(parseSteps('8,400'), 8400);
    expect(parseSteps(' 12 000 '), 12000);
    expect(parseSteps(''), isNull);
    expect(parseSteps('abc'), isNull);
    expect(parseSteps('250000'), isNull);
  });
}
